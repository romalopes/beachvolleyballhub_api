# Transactional merge of two duplicate profiles of the same kind. The source
# row is retained and archived; domain references keep their IDs wherever a
# historical JSON snapshot embeds them.
class ProfileMergeService
  class Error < StandardError; end

  PROFILE_CLASSES = [ PlayerProfile, CoachProfile ].freeze

  def self.merge!(source:, canonical:, actor:, reason:, resolutions: {})
    new(source, canonical, actor, reason, resolutions:).merge!
  end

  def initialize(source, canonical, actor, reason, resolutions: {})
    @source = source
    @canonical = canonical
    @actor = actor
    @reason = reason.to_s.strip
    @resolutions = resolutions || {}
  end

  def merge!
    raise Error, "Only an administrator or curator can merge profiles" unless ProfilePolicy.new(actor: @actor, profile: @source).merge?
    raise Error, "A reason is required" if @reason.blank?
    raise Error, "Profiles must be the same type" unless @source.class == @canonical.class && PROFILE_CLASSES.include?(@source.class)

    result = nil
    @source.class.transaction do
      [ @source.id, @canonical.id ].sort.each { |id| @source.class.lock.find(id) }
      @source.reload
      @canonical.reload
      validate_current_state!
      apply_resolutions!
      conflicts = unique_reference_conflicts
      raise Error, "Merge blocked by conflicting references: #{conflicts.map { |c| c[:type] }.join(', ')}" if conflicts.any? { |c| !c[:auto_resolved] }

      account = ProfileOwnership.account_for(@actor)
      revoke_open_invitations!
      counts = move_references!(conflicts)
      now = Time.current
      @source.update!(status: "archived", archived_at: now,
                      merged_into_profile_id: @canonical.id, merged_at: now,
                      merged_by_account: account)
      result = ProfileMerge.create!(source_profile: @source, canonical_profile: @canonical,
                                    merged_by_account: account, reason: @reason,
                                    reference_counts: counts)
    end
    result
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid => e
    raise Error, "Profile merge could not be completed: #{e.message}"
  end

  private

  def validate_current_state!
    raise Error, "Profiles must be different records" if @source.id == @canonical.id
    raise Error, "Only active profiles can be merged" unless @source.status == "active" && @canonical.status == "active"
    source_account_id = @source.account_id
    canonical_account_id = @canonical.account_id
    unless source_account_id == canonical_account_id
      raise Error, "Profiles linked to different Accounts cannot be merged"
    end
    raise Error, "Source profile has already been merged" if @source.merged_into_profile_id.present? || ProfileMerge.exists?(source_profile: @source)
    raise Error, "Canonical profile is already merged" if @canonical.merged_into_profile_id.present?
    if PlayerClaim.pending.where(claimable: @source).exists? || PlayerClaim.pending.where(claimable: @canonical).exists?
      raise Error, "Resolve pending claims on both profiles before merging"
    end
  end

  def unique_reference_conflicts
    @source.is_a?(PlayerProfile) ? player_conflicts : coach_conflicts
  end

  def player_conflicts
    conflicts = []
    conflicts.concat(training_session_conflicts)
    conflicts.concat(assessment_session_conflicts)
    conflicts.concat(ranking_consolidation_conflicts)
    conflicts << { type: "player_coaches", auto_resolved: false, details: [] } if overlapping_player_coach_periods?(source_column: :player_profile_id,
                                                                                                                  canonical_column: :player_profile_id,
                                                                                                                  counterpart_column: :coach_profile_id)
    conflicts
  end

  def coach_conflicts
    conflicts = []
    conflicts << { type: "player_coaches", auto_resolved: false, details: [] } if overlapping_player_coach_periods?(source_column: :coach_profile_id,
                                                                                                                      canonical_column: :coach_profile_id,
                                                                                                                      counterpart_column: :player_profile_id)
    conflicts
  end

  def training_session_conflicts
    duplicate_sessions = TrainingSessionParticipant.where(player_profile_id: @source.id)
                                                    .where(training_session_id: TrainingSessionParticipant.where(player_profile_id: @canonical.id).select(:training_session_id))
                                                    .joins(:training_session)
                                                    .pluck(:training_session_id, "training_sessions.title")

    return [] if duplicate_sessions.empty?

    [{ type: "training_session_participants", auto_resolved: false, details: duplicate_sessions.map { |id, title| { session_id: id, session_name: title } } }]
  end

  def assessment_session_conflicts
    # Check for assessment sessions where both profiles participate
    source_parts = AssessmentSessionParticipant.where(player_profile_id: @source.id).select(:assessment_session_id, :inclusion)
    canonical_parts = AssessmentSessionParticipant.where(player_profile_id: @canonical.id).select(:assessment_session_id, :inclusion)

    # Find sessions where both profiles have participants
    conflicting_sessions = source_parts
                              .joins("INNER JOIN assessment_session_participants canonical_parts ON canonical_parts.assessment_session_id = assessment_session_participants.assessment_session_id")
                              .joins("INNER JOIN assessment_sessions ON assessment_sessions.id = assessment_session_participants.assessment_session_id")
                              .where(canonical_parts: { player_profile_id: @canonical.id })
                              .pluck("assessment_session_participants.assessment_session_id", "assessment_session_participants.inclusion", "canonical_parts.inclusion", "assessment_sessions.name")

    return [] if conflicting_sessions.empty?

    # Separate auto-resolvable (different inclusion) from conflicts (same inclusion)
    auto_resolved = []
    conflicts = []

    conflicting_sessions.each do |session_id, source_inclusion, canonical_inclusion, session_name|
      if source_inclusion != canonical_inclusion
        # Different inclusion statuses - can keep both after merge (new unique index allows this)
        auto_resolved << { session_id: session_id, session_name: session_name, source_inclusion: source_inclusion, canonical_inclusion: canonical_inclusion }
      else
        # Same inclusion - true conflict requiring user resolution
        conflicts << { session_id: session_id, session_name: session_name, source_inclusion: source_inclusion, canonical_inclusion: canonical_inclusion }
      end
    end

    result = []
    result << { type: "assessment_session_participants", auto_resolved: true, details: auto_resolved } if auto_resolved.any?
    result << { type: "assessment_session_participants", auto_resolved: false, details: conflicts } if conflicts.any?
    result
  end

  def ranking_consolidation_conflicts
    duplicate_consolidations = RankingConsolidationRow.where(player_profile_id: @source.id)
                                                       .where(ranking_consolidation_id: RankingConsolidationRow.where(player_profile_id: @canonical.id).select(:ranking_consolidation_id))
                                                       .joins(:ranking_consolidation)
                                                       .pluck(:ranking_consolidation_id, "ranking_consolidations.name")

    return [] if duplicate_consolidations.empty?

    [{ type: "ranking_consolidation_rows", auto_resolved: false, details: duplicate_consolidations.map { |id, name| { consolidation_id: id, consolidation_name: name } } }]
  end

  # A merge may safely combine two non-overlapping historical periods for the
  # same pair. Any inclusive date overlap would make the resulting history
  # invalid, even when the start dates differ and both periods are ended.
  def overlapping_player_coach_periods?(source_column:, canonical_column:, counterpart_column:)
    PlayerCoach.where(source_column => @source.id)
               .joins("INNER JOIN player_coaches canonical_rows ON canonical_rows.#{counterpart_column} = player_coaches.#{counterpart_column}")
               .where(canonical_rows: { canonical_column => @canonical.id })
               .where("(player_coaches.end_date IS NULL OR canonical_rows.start_date <= player_coaches.end_date) " \
                       "AND (canonical_rows.end_date IS NULL OR player_coaches.start_date <= canonical_rows.end_date)")
               .exists?
  end

  def revoke_open_invitations!
    ClaimInvitation.where(claimable: @source, status: "active").find_each do |invitation|
      invitation.update!(status: invitation.expires_at <= Time.current ? "expired" : "revoked",
                         revoked_at: invitation.expires_at <= Time.current ? nil : Time.current)
    end
  end

  # Apply user resolutions before the conflict check. Resolutions can:
  #   - "make_excluded" (assessment sessions): change source's inclusion to 'excluded'
  #     so it differs from canonical and can coexist after merge
  #   - "skip_source" (any conflict type): mark this session/consolidation to be
  #     skipped when moving references
  def apply_resolutions!
    @resolutions.each do |type, session_resolutions|
      case type
      when "assessment_session_participants"
        session_resolutions.each do |session_id, action|
          case action
          when "make_excluded"
            AssessmentSessionParticipant
              .where(player_profile_id: @source.id, assessment_session_id: session_id)
              .update_all(inclusion: "excluded")
          end
        end
      end
    end
  end

  def move_references!(conflicts)
    # This is intentionally an explicit list of profile foreign keys. Snapshot
    # JSON and person-owned memberships remain attached to the retained source
    # records so the merge never rewrites historical evidence indiscriminately.
    counts = {}
    if @source.is_a?(PlayerProfile)
      counts["assessments_as_player"] = Assessment.where(player_profile_id: @source.id).update_all(player_profile_id: @canonical.id)
      counts["training_session_participants"] = move_training_session_participants(conflicts)
      counts["assessment_session_participants"] = move_assessment_session_participants(conflicts)
      counts["ranking_consolidation_rows"] = move_ranking_consolidation_rows(conflicts)
      counts["player_coaches"] = PlayerCoach.where(player_profile_id: @source.id).update_all(player_profile_id: @canonical.id)
    else
      counts["assessments_as_coach"] = Assessment.where(coach_profile_id: @source.id).update_all(coach_profile_id: @canonical.id)
      counts["assessment_sessions"] = AssessmentSession.where(coach_profile_id: @source.id).update_all(coach_profile_id: @canonical.id)
      counts["player_coaches"] = PlayerCoach.where(coach_profile_id: @source.id).update_all(coach_profile_id: @canonical.id)
    end
    counts
  end

  def move_training_session_participants(conflicts)
    # Training session participants have no status to differentiate - all conflicts need manual resolution
    # For now, skip the conflicting sessions (they'll need manual resolution after merge)
    conflict = conflicts.find { |c| c[:type] == "training_session_participants" && !c[:auto_resolved] }
    if conflict
      session_ids = conflict[:details].map { |d| d[:session_id] }
      TrainingSessionParticipant.where(player_profile_id: @source.id).where.not(training_session_id: session_ids).update_all(player_profile_id: @canonical.id)
    else
      TrainingSessionParticipant.where(player_profile_id: @source.id).update_all(player_profile_id: @canonical.id)
    end
  end

  def move_assessment_session_participants(conflicts)
    # For assessment sessions, skip the auto-resolved ones (different inclusion statuses)
    # as they can coexist. Only update the non-conflicting ones.
    auto_resolved = conflicts.find { |c| c[:type] == "assessment_session_participants" && c[:auto_resolved] }
    conflicts_requiring_resolution = conflicts.find { |c| c[:type] == "assessment_session_participants" && !c[:auto_resolved] }

    skip_session_ids = []
    skip_session_ids.concat(auto_resolved[:details].map { |d| d[:session_id] }) if auto_resolved
    skip_session_ids.concat(conflicts_requiring_resolution[:details].map { |d| d[:session_id] }) if conflicts_requiring_resolution

    if skip_session_ids.any?
      AssessmentSessionParticipant.where(player_profile_id: @source.id).where.not(assessment_session_id: skip_session_ids).update_all(player_profile_id: @canonical.id)
    else
      AssessmentSessionParticipant.where(player_profile_id: @source.id).update_all(player_profile_id: @canonical.id)
    end
  end

  def move_ranking_consolidation_rows(conflicts)
    conflict = conflicts.find { |c| c[:type] == "ranking_consolidation_rows" && !c[:auto_resolved] }
    if conflict
      consolidation_ids = conflict[:details].map { |d| d[:consolidation_id] }
      RankingConsolidationRow.where(player_profile_id: @source.id).where.not(ranking_consolidation_id: consolidation_ids).update_all(player_profile_id: @canonical.id)
    else
      RankingConsolidationRow.where(player_profile_id: @source.id).update_all(player_profile_id: @canonical.id)
    end
  end
end
