# Protected-reference checks and authorization for the issue's narrowly-scoped
# profile hard-delete capability. Associations are also restrictive in models.
#
# Assessment history protects a profile only once it was published or retracted
# (`active` / `withdrawn`). Drafts are the recorder's work in progress — they
# neither block the delete nor survive it: destroy! discards them through
# Assessment.discard_drafts, the same rule a deleted session applies to its own
# drafts.
class ProfileDeletionBlocker
  class Blocked < StandardError
    attr_reader :references

    def initialize(message, references: [])
      @references = references
      super(message)
    end
  end

  def self.blockers(profile)
    blockers = []
    # Profiles are independent records. Their own protected history is checked
    # below; an optional Account does not make a sibling profile a dependency.
    if profile.is_a?(PlayerProfile)
      # Drafts are not protected history; see the class comment and destroy!.
      blockers << "assessments" if profile.assessments.where.not(status: "draft").exists?
      blockers << "training_session_participants" if profile.training_session_participants.exists?
      blockers << "assessment_session_participants" if profile.assessment_session_participants.exists?
      blockers << "player_coaches" if profile.player_coaches.exists?
      blockers << "ranking_consolidation_rows" if profile.ranking_consolidation_rows.exists?
      blockers << "ranking_snapshots" if RankingConsolidationSession.where("ranking_snapshot @> ?::jsonb", [ { player_profile_id: profile.id } ].to_json).exists?
      blockers << "player_claims" if PlayerClaim.where(claimable: profile).or(PlayerClaim.where(player_profile_id: profile.id)).exists?
      blockers << "claim_invitations" if ClaimInvitation.where(claimable: profile).exists?
    else
      blockers << "assessments" if profile.assessments.where.not(status: "draft").exists?
      blockers << "assessment_sessions" if profile.assessment_sessions.exists?
      blockers << "player_coaches" if profile.player_coaches.exists?
      blockers << "player_claims" if PlayerClaim.where(claimable: profile).exists?
      blockers << "claim_invitations" if ClaimInvitation.where(claimable: profile).exists?
    end
    blockers << "profile_merge_audit" if ProfileMerge.where(source_profile: profile).or(ProfileMerge.where(canonical_profile: profile)).exists?
    blockers << "profile_merge_links" if profile.merged? || profile.merged_profiles.exists?
    blockers.uniq
  end

  def self.authorized?(profile:, user:)
    ProfilePolicy.new(actor: user, profile: profile).destroy?
  end

  def self.destroy!(profile:, user:)
    profile.class.transaction do
      profile.with_lock do
        raise Blocked, "Forbidden" unless authorized?(profile: profile, user: user)

        references = blockers(profile)
        raise Blocked.new("Profile has protected history", references: references) if references.any?

        # Draft assessments — a standalone draft, or rows orphaned when their
        # session was deleted — are work in progress, not history: they go with
        # the profile instead of blocking it.
        Assessment.discard_drafts(profile.assessments)

        profile.destroy!
      end
    end
  rescue ActiveRecord::InvalidForeignKey
    raise Blocked.new("A protected reference was added concurrently; profile was not deleted", references: blockers(profile))
  end
end
