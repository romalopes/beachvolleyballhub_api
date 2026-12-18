module Api
  module V1
    # Players are PlayerProfile records, optionally linked to an Account.
    #
    # Access is governed by ProfilePolicy: linked Accounts can view their own
    # profiles, while catalogue access remains role-based. Players, coaches,
    # curators, and admins may create player profiles. A player with no account
    # can be recorded and used immediately — no Account is created.
    class PlayersController < ApplicationController
      include ContentAuthorization
      include Pagination
      include NestedOrganisationMembershipAuthorization
      include ProfileCreationMemberships

      before_action :require_authentication
      before_action :set_player, only: %i[show update merge destroy calculate_skill_level skill_level_sources set_primary]
      before_action :validate_status_filter!, only: :index

      # Permitted input.
      PROFILE_ATTRS = %i[display_name email preferred_position preferred_function self_reported_level status visibility].freeze

      # Serializable output.
      PROFILE_ONLY = %i[id account_id display_name email preferred_position preferred_function self_reported_level status visibility archived_at merged_into_profile_id merged_at created_at updated_at official_skill_level official_skill_level_score official_skill_level_source_type official_skill_level_source_id official_skill_level_calculated_at].freeze
      PROFILE_METHODS = %i[full_name account_status player_profile_id official_skill_level_source_name].freeze
      DETAIL_METHODS = PROFILE_METHODS + %i[training_session_count]

      def index
        authorize PlayerProfile, :index?

        # Archived players are hidden from the catalogue by default (they are no
        # longer schedulable) but stay reachable with `?status=archived`, which
        # is how the SPA offers "show archived" and "restore".
        #
        # Visibility is the soft variant: other coaches' private players are
        # hidden from the listing, but the training form's picker must still
        # see everyone (`?include_private=1`) because visibility never blocks
        # scheduling. `?mine=1` narrows to the players this user recorded.
        players = policy_scope(profile_scope)
                  .includes(account: :contact_detail)
                  .left_joins(account: :contact_detail)
                  .order(contact_details: { last_name: :asc, first_name: :asc }, player_profiles: { id: :asc })

        if params[:q].present?
          term = "%#{params[:q]}%"
          email_clause = Current.user.admin? ? " OR contact_details.email ILIKE :t" : ""
          players = players.where("contact_details.last_name ILIKE :t OR contact_details.first_name ILIKE :t#{email_clause} OR player_profiles.display_name ILIKE :t",
                                  t: term)
        end
        if params[:email].present? && Current.user.admin?
          players = players.where(contact_details: { email: params[:email] })
        end
        unless params[:include_private].present?
          players = players.visible_to(Current.user)
        end
        if params[:mine].present?
          players = players.owned_by(Current.user)
        end

        records, meta = paginate(players)

      # Dedup: one primary profile per account when searching with ?q=
      # Primary = active profile with latest updated_at, id DESC tiebreak
      # Plus unlinked profiles (account_id: nil) always pass through
      if params[:q].present?
        # Sort by updated_at DESC, id DESC so primary (latest) comes first per account
        sorted_records = records.sort_by { |p| [-p.updated_at.to_i, -p.id.to_i] }
        # Dedup the sorted records array: keep first profile per account_id, plus unlinked
        seen_account_ids = Set.new
        deduped = sorted_records.reject do |profile|
          if profile.account_id.nil?
            # Always include unlinked profiles
            false
          else
            seen_account_ids.include?(profile.account_id)
          end
        end
        # For linked profiles, keep only the first per account (already sorted by updated_at DESC)
        grouped = {}
        sorted_records.each do |p|
          acct_id = p.account_id
          if acct_id.nil?
            grouped[nil] ||= p
          elsif !grouped.key?(acct_id)
            grouped[acct_id] = p
          end
        end
        records = (grouped.values + deduped)
      end

      render json: {
        data: records.map { |profile| serialize(profile) },
        meta: meta
      }
      end

      # Soft visibility: a private player is 404 to a coach who neither owns
      # them nor is a curator/admin (the same as not existing, so the catalogue
      # and the detail can never disagree).
      def show
        authorize @player, :show?

        payload = @player.as_json(
          only: PROFILE_ONLY,
          include: {
            # `name` is a User method, not a column: `only:` alone would drop
            # it and the SPA would render an empty "Created By".
            created_by: { only: %i[id], methods: :name },
            account: { only: :id, methods: :full_name },
            training_session_participants: {
              only: %i[id status notes created_at],
              include: {
                training_session: { only: %i[id title starts_at ends_at location status visibility] }
              }
            }
          },
          methods: DETAIL_METHODS
        )
        # `as_json(include:)` drops a nil `belongs_to`, but the SPA relies on
        # the key always being present (nil = recorded before Phase C).
        payload["created_by"] = nil unless payload.key?("created_by")
        payload["account"] = nil unless payload.key?("account")
        payload["organisation_memberships"] = organisation_membership_payloads(membership_subject_for(@player))
        payload["group_memberships"] = group_membership_payloads(membership_subject_for(@player))
        redact_contact!(payload, @player)

        # Coaching history (plan 4.2): the count is published rows only, and
        # the history is whatever exists for this caller — drafts and
        # withdrawn rows reach their stakeholders through Assessment.visible_to
        # and never leak to anybody else.
        payload["assessment_count"] = @player.active_assessment_count
        payload["assessments"] = Assessment.visible_to(Current.user)
                                         .where(player_profile_id: @player.id)
                                         .ordered
                                         .includes(:discipline, :assessment_definition, :assessment_session, :created_by,
                                                   coach_profile: :account)
                                         .map { |assessment| assessment_payload(assessment) }

        render json: payload
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Player not found" }, status: :not_found
      end

      # POST /api/v1/players/:id/calculate_skill_level
      # Calculates a player's official skill level from a published assessment source.
      # Body: { source_type: "AssessmentSession" | "RankingConsolidation", source_id: integer }
      def calculate_skill_level
        authorize @player, :show?

        source_type = params[:source_type]
        source_id = params[:source_id]

        unless %w[AssessmentSession RankingConsolidation].include?(source_type)
          return render json: { errors: ["Invalid source_type. Must be 'AssessmentSession' or 'RankingConsolidation'."] },
                        status: :unprocessable_entity
        end

        unless source_id.present? && source_id.to_i.positive?
          return render json: { errors: ["source_id must be a positive integer."] }, status: :unprocessable_entity
        end

        source = source_type.constantize.find_by(id: source_id)
        unless source
          return render json: { errors: ["Source not found."] }, status: :not_found
        end

        result = ::PlayerSkillLevelInference.call(
          player_profile: @player,
          source: source,
          current_user: Current.user
        )

        render json: serialize(result).merge(
          "official_skill_level" => result.official_skill_level,
          "official_skill_level_score" => result.official_skill_level_score,
          "official_skill_level_source_type" => result.official_skill_level_source_type,
          "official_skill_level_source_id" => result.official_skill_level_source_id,
          "official_skill_level_calculated_at" => result.official_skill_level_calculated_at
        )
      rescue PlayerSkillLevelInference::Error => e
        render json: { errors: e.errors }, status: :unprocessable_entity
      rescue ActiveRecord::RecordNotFound
        render json: { errors: ["Source not found."] }, status: :not_found
      end

      # GET /api/v1/players/:id/skill_level_sources
      # Returns the published sources an official skill level can be derived from
      # for this player: sessions whose ranking scored them, and published
      # consolidations whose frozen rows include them.
      #
      # The list mirrors PlayerSkillLevelInference deliberately — it reads the same
      # ranking the calculation reads, and applies the same "only the author's
      # consolidations" rule — so the page never offers a source the calculation
      # would then refuse.
      def skill_level_sources
        authorize @player, :show?

        # Merged profiles delegate to the surviving one, exactly as inference does.
        canonical = @player.canonical_profile

        sessions = policy_scope(AssessmentSession)
                   .where(status: "published")
                   .where(eligible_for_skill_level_calculation: true)
                   .where(id: AssessmentSessionParticipant.included
                                                    .where(player_profile_id: canonical.id)
                                                    .select(:assessment_session_id))
                   .includes(:assessment_definition, coach_profile: :account)
                   .select { |session| ranked_for?(session, canonical) }
                   .map do |session|
          ranking = AssessmentSessionRanking.new(session).call
          entry = ranking[:ranking].find { |r| r[:player_profile_id] == canonical.id }
          score = entry&.fetch(:overall_score, nil)
          level = score.present? ? SkillLevelCalculator::SkillLevelFromScore.call(score) : nil
          {
            id: session.id,
            name: session.name,
            scheduled_on: session.scheduled_on,
            public_slug: session.public_slug,
            coach_name: session.coach_profile&.full_name,
            coach_account_name: session.coach_profile&.account&.full_name,
            score: score,
            preview_level: level,
            source_type: "AssessmentSession",
          }
        end

        consolidations = usable_consolidations(canonical)
                   .where(eligible_for_skill_level_calculation: true)
                   .map do |consolidation|
          score = consolidation.rows.find_by(player_profile: canonical)&.average_score
          {
            id: consolidation.id,
            name: consolidation.name,
            status: consolidation.status,
            status_label: consolidation.status_label,
            published_at: consolidation.published_at,
            session_count: consolidation.assessment_sessions.size,
            player_count: consolidation.rows.size,
            score: score,
            preview_level: score.present? ? SkillLevelCalculator::SkillLevelFromScore.call(score) : nil,
            source_type: "RankingConsolidation",
          }
        end

        render json: { assessment_sessions: sessions, ranking_consolidations: consolidations }
      rescue ActiveRecord::RecordNotFound
        render json: { errors: [ "Player not found." ] }, status: :not_found
      end

      # Player-profile creation includes player, coach, curator, and admin
      # roles. Account linking remains opt-in and is handled below.
      def create
        authorize PlayerProfile, :create?
        attributes = player_params
        membership_attributes = profile_membership_params
        link_to_account = ActiveModel::Type::Boolean.new.cast(params.dig(:player, :player_profile, :link_to_account))
        account = Current.user&.account
        if link_to_account
          if account.nil?
            return render json: { errors: [ "Your account is not ready to create a player profile." ] }, status: :unprocessable_entity
          end
          if account.player_profiles.exists?
            return render json: { errors: [ "Your account already has a player profile." ] }, status: :conflict
          end
          attributes = attributes.merge(account_id: account.id)
        elsif policy(PlayerProfile).create?
          # Authorized flow: create an unlinked player profile.
        else
          return render json: { errors: [ "Your account is not ready to create a player profile." ] }, status: :unprocessable_entity
        end
        profile = PlayerProfile.new(attributes)
        saved = PlayerProfile.transaction do
          ProfileOwnership.stamp!(profile, Current.user)
          unless profile.save
            raise ActiveRecord::Rollback
          end

          next true if create_profile_memberships!(profile: profile, attributes: membership_attributes)

          raise ActiveRecord::Rollback
        end
        return if performed?

        if saved
          render json: serialize(profile).merge("possible_duplicates" => []),
                 status: :created
        else
          render json: { errors: profile.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # Editing a profile is a content change. Identity consolidation is explicit
      # through the merge endpoint rather than hidden inside an update.
      #
      # Soft visibility applies to the edit too: a coach may not edit a private
      # player they cannot see (404, same as show), and the visibility switch
      # itself may be flipped only by the owner or an admin.
      def update
        authorize @player, :show?
        authorize @player, :update?

        update_params = player_update_params
        requested_visibility = update_params[:visibility] || update_params["visibility"]
        if requested_visibility.present? && requested_visibility.to_s != @player.visibility.to_s &&
           !policy(@player).change_visibility?
          authorize @player, :change_visibility?
        end

        requested_status = update_params[:status] || update_params["status"]
        if requested_status.present? && requested_status.to_s != @player.status.to_s
          authorize @player, :archive?
        end

        if @player.merged?
          return render json: { errors: [ "A merged profile cannot be edited" ] }, status: :unprocessable_entity
        end

        if @player.update(update_params)
          render json: serialize(@player).merge("possible_duplicates" => [])
        else
          render json: { errors: @player.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # Marks this player profile as the primary profile for its account.
      # Admin, curator, or the account owner may set a profile as primary.
      def set_primary
        unless Current.user.admin? || Current.user.curator?
          account = Current.user&.account
          unless account && @player.account_id == account.id
            return render json: { error: "Forbidden" }, status: :forbidden
          end
        end

        @player.set_as_primary!
        render json: serialize(@player).merge(is_primary: @player.is_primary)
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      def merge
        authorize @player, :merge?

        canonical = PlayerProfile.find(params.require(:canonical_profile_id))
        resolutions = params[:resolutions]&.permit! || {}
        result = ProfileMergeService.merge!(source: @player, canonical: canonical,
                                            actor: Current.user, reason: params[:reason],
                                            resolutions: resolutions)
        render json: { id: result.id, source_profile_id: result.source_profile_id,
                       canonical_profile_id: result.canonical_profile_id,
                       reference_counts: result.reference_counts, merged_at: result.created_at }
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Profile not found" }, status: :not_found
      rescue ProfileMergeService::Error => e
        # Check if the error message contains conflict details we can parse
        if e.message.start_with?("Merge blocked by conflicting references:")
          # The conflict types are in the error message, but we'd need to re-check for details
          # For now, return the message and a conflict flag
          render json: { 
            error: e.message, 
            conflicts: extract_merge_conflicts(@player, canonical),
            conflict_types: e.message.split(": ").last.split(", ")
          }, status: :conflict
        else
          render json: { errors: [ e.message ] }, status: :conflict
        end
      end

      def extract_merge_conflicts(source, canonical)
        conflicts = []
        
        # Check training session conflicts
        duplicate_sessions = TrainingSessionParticipant.where(player_profile_id: source.id)
                                                        .where(training_session_id: TrainingSessionParticipant.where(player_profile_id: canonical.id).select(:training_session_id))
                                                        .joins(:training_session)
                                                        .pluck(:training_session_id, "training_sessions.title")
        if duplicate_sessions.any?
          conflicts << { 
            type: "training_session_participants", 
            auto_resolved: false, 
            details: duplicate_sessions.map { |id, title| { session_id: id, session_name: title } } 
          }
        end

        # Check assessment session conflicts
        source_parts = AssessmentSessionParticipant.where(player_profile_id: source.id).select(:assessment_session_id, :inclusion)
        canonical_parts = AssessmentSessionParticipant.where(player_profile_id: canonical.id).select(:assessment_session_id, :inclusion)
        
        conflicting_sessions = source_parts
                                  .joins("INNER JOIN assessment_session_participants canonical_parts ON canonical_parts.assessment_session_id = assessment_session_participants.assessment_session_id")
                                  .joins("INNER JOIN assessment_sessions ON assessment_sessions.id = assessment_session_participants.assessment_session_id")
                                  .where(canonical_parts: { player_profile_id: canonical.id })
                                  .pluck("assessment_session_participants.assessment_session_id", "assessment_session_participants.inclusion", "canonical_parts.inclusion", "assessment_sessions.name")
        
        if conflicting_sessions.any?
          auto_resolved = []
          conflicts_requiring_resolution = []
          
          conflicting_sessions.each do |session_id, source_inclusion, canonical_inclusion, session_name|
            if source_inclusion != canonical_inclusion
              auto_resolved << { session_id: session_id, session_name: session_name, source_inclusion: source_inclusion, canonical_inclusion: canonical_inclusion }
            else
              conflicts_requiring_resolution << { session_id: session_id, session_name: session_name, source_inclusion: source_inclusion, canonical_inclusion: canonical_inclusion }
            end
          end
          
          if auto_resolved.any?
            conflicts << { type: "assessment_session_participants", auto_resolved: true, details: auto_resolved }
          end
          if conflicts_requiring_resolution.any?
            conflicts << { type: "assessment_session_participants", auto_resolved: false, details: conflicts_requiring_resolution }
          end
        end

        # Check ranking consolidation conflicts
        duplicate_consolidations = RankingConsolidationRow.where(player_profile_id: source.id)
                                                           .where(ranking_consolidation_id: RankingConsolidationRow.where(player_profile_id: canonical.id).select(:ranking_consolidation_id))
                                                           .joins(:ranking_consolidation)
                                                           .pluck(:ranking_consolidation_id, "ranking_consolidations.name")
        if duplicate_consolidations.any?
          conflicts << { 
            type: "ranking_consolidation_rows", 
            auto_resolved: false, 
            details: duplicate_consolidations.map { |id, name| { consolidation_id: id, consolidation_name: name } } 
          }
        end

        conflicts
      end

      def destroy
        authorize @player, :destroy?
        ProfileDeletionBlocker.destroy!(profile: @player, user: Current.user)
        head :no_content
      rescue ProfileDeletionBlocker::Blocked => e
        status = e.message == "Forbidden" ? :forbidden : :unprocessable_entity
        render json: { error: e.message, blockers: e.references }, status: status
      rescue ActiveRecord::RecordNotDestroyed
        render json: { error: "Profile could not be deleted", blockers: @player.errors.full_messages }, status: :unprocessable_entity
      end

      private

      # The catalogue lists active players; an explicit status filter replaces
      # that default instead of adding to it (filtering `.active` *and* archived
      # could only ever return nothing).
      def profile_scope
        status = params[:status].presence

        status ? PlayerProfile.where(status: status) : PlayerProfile.active
      end

      def validate_status_filter!
        return if params[:status].blank? || PlayerProfile::STATUSES.include?(params[:status])

        render json: { errors: [ "status is not included in the list" ] }, status: :unprocessable_entity
      end

      def set_player
        @player = PlayerProfile
                    .includes(:account, :created_by, training_session_participants: :training_session)
                    .find(params[:id])
      end

      # The same ranking the inference service reads, so a session is offered only
      # when the player's row is complete and scored. A partial row would be a
      # source the calculation refuses.
      def ranked_for?(session, profile)
        AssessmentSessionRanking.new(session).call[:ranking]
                                .any? { |row| row[:player_profile_id] == profile.id }
      end

      # Published consolidations whose frozen rows scored the player. Inference
      # authorises a consolidation by its author (oversight excepted), so listing
      # somebody else's would offer a calculation that always fails.
      def usable_consolidations(profile)
        scope = RankingConsolidation.ordered
                                    .where(status: "published")
                                    .where(id: RankingConsolidationRow
                                                 .where(player_profile_id: profile.id)
                                                 .where.not(average_score: nil)
                                                 .select(:ranking_consolidation_id))
                                    .includes(:assessment_definition, :assessment_sessions, :rows)
        return scope if Current.user&.admin? || Current.user&.curator?

        scope.where(created_by_id: Current.user&.id)
      end

      def serialize(profile)
        can_view_contact = can_view_contact_details?(profile)
        payload = profile.as_json(
          only: PROFILE_ONLY,
          include: {
            # `name` is a User method, not a column: `only:` alone would drop
            # it and the SPA would render an empty "Created By".
            created_by: { only: %i[id], methods: :name },
            account: { only: :id, methods: :full_name }
          },
          methods: PROFILE_METHODS
        )
        # `as_json(include:)` drops a nil `belongs_to`, but the SPA relies on
        # the key always being present (nil = recorded before Phase C).
        payload["created_by"] = nil unless payload.key?("created_by")
        payload["account"] = nil unless payload.key?("account")
        payload
      end

      def assessment_payload(assessment)
        payload = assessment.metadata.stringify_keys
        payload["assessment_definition_id"] = assessment.assessment_definition_id
        payload["assessment_definition"] = if assessment.assessment_definition
          {
            "id" => assessment.assessment_definition.id,
            "name" => assessment.assessment_definition.name,
            "status" => assessment.assessment_definition.status
          }
        end
        payload["created_by"] = if assessment.created_by
          { "id" => assessment.created_by.id, "name" => assessment.created_by.name }
        end
        payload["coach_profile"] = {
          "id" => assessment.coach_profile.id,
          "display_name" => assessment.coach_profile.display_name,
          "account_name" => assessment.coach_profile.account&.full_name&.presence
        }
        payload["coach_name"] = assessment.coach_profile.display_name
        payload["coach_account_name"] = assessment.coach_profile.account&.full_name&.presence
        payload["assessment_session_id"] = assessment.assessment_session_id
        payload["assessment_session"] = if assessment.assessment_session
          {
            "id" => assessment.assessment_session.id,
            "name" => assessment.assessment_session.name,
            "scheduled_on" => assessment.assessment_session.scheduled_on
          }
        end
        payload["assessment_session_name"] = assessment.assessment_session&.name
        payload["assessment_session_scheduled_on"] = assessment.assessment_session&.scheduled_on
        payload
      end

      # A claimed profile's roster memberships are transferred to its Account.
      # Before that claim, the profile itself is the membership subject. Show one
      # canonical subject so a transitional data state cannot render duplicates.
      def membership_subject_for(profile)
        profile.account || profile
      end

      def organisation_membership_payloads(subject)
        OrganisationMembership.where(memberable: subject).includes(:organisation).order(:id).map do |membership|
          membership.metadata.merge(
            organisation: {
              id: membership.organisation.id,
              name: membership.organisation.name,
              slug: membership.organisation.slug,
              status: membership.organisation.status
            }
          )
        end
      end

      def group_membership_payloads(subject)
        GroupMembership.where(memberable: subject).includes(group: :organisation).order(:id).map do |membership|
          group = membership.group
          {
            id: membership.id,
            account_id: membership.account_id,
            memberable_type: membership.memberable_type,
            memberable_id: membership.memberable_id,
            group_id: membership.group_id,
            role: membership.role,
            status: membership.status,
            joined_at: membership.joined_at,
            left_at: membership.left_at,
            group: {
              id: group.id,
              name: group.name,
              status: group.status,
              organisation: group.organisation && {
                id: group.organisation.id,
                name: group.organisation.name,
                slug: group.organisation.slug
              }
            }
          }
        end
      end

      def can_view_contact_details?(profile)
        user = Current.user
        return false unless user
        return true if user.admin?

        account = user.account
        account && profile.account_id == account.id
      end

      def redact_contact!(payload, profile)
        return if can_view_contact_details?(profile)

        payload.delete("contact_detail")
      end

      def player_params
        attrs = params.require(:player)
        profile_attrs = normalize_attrs(attrs[:player_profile] || attrs[:player_profile_attributes] || {}, PROFILE_ATTRS)

        profile_attrs
      end

      def player_update_params
        attrs = params.require(:player)
        profile_attrs = normalize_attrs(attrs[:player_profile] || attrs[:player_profile_attributes] || {}, PROFILE_ATTRS)

        profile_attrs
      end

      def profile_membership_params
        normalize_attrs(params.require(:player), %i[organisation_id group_id])
      end

      def normalize_attrs(source, allowed)
        if source.respond_to?(:permit)
          source.permit(*allowed).to_h
        else
          source.stringify_keys.slice(*allowed.map(&:to_s))
        end
      end
    end
  end
end
