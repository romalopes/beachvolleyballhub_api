module Api
  module V1
    class MeController < ApplicationController
      before_action :require_authentication

      def show
        user = Current.user
        account = user.account
        # Primary profiles: one per account (latest active updated_at, id tiebreak),
        # or unlinked profile if no active linked profile exists.
        if account
          primary_player = PlayerProfile.where(account_id: account.id, status: "active")
            .order("updated_at DESC, id DESC")
            .first
          primary_coach = CoachProfile.where(account_id: account.id, status: "active")
            .order("updated_at DESC, id DESC")
            .first
        else
          primary_player = nil
          primary_coach = nil
        end
        player_profiles = account ? account.player_profiles.order(:id).to_a : []
        coach_profiles = account ? account.coach_profiles.order(:id).to_a : []
        # Keep a deterministic legacy default for older SPA clients. New clients
        # should use the complete collection and submit the chosen profile ID.
        # The `player_profile_id` / `coach_profile_id` below remain the legacy
        # defaults (first profile by id), while the new `primary_*_profile_id`
        # fields expose the "last active" primary per the plan.
        legacy_player_profile = player_profiles.first
        legacy_coach_profile = coach_profiles.select { |profile| profile.status == "active" }.first
        payload = {
          id: user.id,
          name: user.name,
          email_address: user.email_address,
          roles: user.roles.pluck(:name),
          # The SPA records assessments against profiles, not accounts: the
          # assessor defaults to `coach_profile_id`, a missing one explains
          # the "no coach profile yet" affordance, and `player_profile_id`
          # keeps the caller's own player row out of the assessable picker.
          account_id: account&.id,
          account_slug: account&.slug,
          player_profile_id: legacy_player_profile&.id,
          primary_player_profile_id: primary_player&.id,
          player_profile_ids: player_profiles.map(&:id),
          player_profiles: player_profiles.map do |profile|
            {
              id: profile.id,
              display_name: profile.display_name,
              preferred_position: profile.preferred_position,
              preferred_function: profile.preferred_function,
              self_reported_level: profile.self_reported_level,
              status: profile.status,
              visibility: profile.visibility,
              is_primary: profile.primary?,
              # Identity page shows merged profiles: the canonical id and merge
              # timestamp let it link to the surviving profile instead of
              # pretending the archived row is still current.
              merged_into_profile_id: profile.merged_into_profile_id,
              merged_at: profile.merged_at,
              official_skill_level: profile.official_skill_level,
              official_skill_level_score: profile.official_skill_level_score,
              official_skill_level_source_type: profile.official_skill_level_source_type,
              official_skill_level_source_id: profile.official_skill_level_source_id,
              official_skill_level_calculated_at: profile.official_skill_level_calculated_at,
              # Assessments for this profile. Serialized with the same fields the
              # assessments catalogue shows (coach, session, date, recorder and
              # canonical score) so the Identity card can render catalogue-style
              # rows from this single payload. `/assessments` itself is gated to
              # training managers, so the player's own page cannot reuse it.
              assessments: profile.assessments.active
                .includes(:assessment_definition, :assessment_session,
                          { coach_profile: :account }, :created_by)
                .map do |assessment|
                {
                  id: assessment.id,
                  status: assessment.status,
                  created_at: assessment.created_at,
                  updated_at: assessment.updated_at,
                  # Assessment definition details
                  assessment_definition_id: assessment.assessment_definition_id,
                  assessment_definition_name: assessment.assessment_definition&.name,
                  # Coach who recorded the assessment
                  coach_profile_id: assessment.coach_profile_id,
                  coach_name: assessment.coach_profile&.display_name,
                  coach_account_name: assessment.coach_profile&.account&.full_name&.presence,
                  # Assessment session
                  assessment_session_id: assessment.assessment_session_id,
                  assessment_session: assessment.assessment_session && {
                    id: assessment.assessment_session.id,
                    name: assessment.assessment_session.name,
                    scheduled_on: assessment.assessment_session.scheduled_on,
                    public_slug: assessment.assessment_session.public_slug
                  },
                  assessment_session_name: assessment.assessment_session&.name,
                  assessment_session_scheduled_on: assessment.assessment_session&.scheduled_on,
                  # Canonical score plus the display scales the SPA shows
                  score: assessment.score,
                  scale: assessment.scale,
                  reported_value: assessment.reported_value,
                  ten_scale: assessment.ten_scale,
                  five_scale: assessment.five_scale,
                  # Provenance: who recorded the row (nil-safe, like the catalogue)
                  created_by: assessment.created_by && {
                    id: assessment.created_by.id,
                    name: assessment.created_by.name
                  }
                }
              end
            }
          end,
          coach_profile_id: legacy_coach_profile&.id,
          primary_coach_profile_id: primary_coach&.id,
          coach_profile_ids: coach_profiles.map(&:id),
          coach_profiles: coach_profiles.map do |profile|
            {
              id: profile.id,
              display_name: profile.display_name,
              coaching_level: profile.coaching_level,
              qualifications: profile.qualifications,
              status: profile.status,
              is_primary: profile.primary?
            }
          end,
          organisation_memberships: account ? account.organisation_memberships.includes(:organisation).order(:id).map do |membership|
            {
              id: membership.id,
              account_id: membership.account_id,
              organisation_id: membership.organisation_id,
              role: membership.role,
              status: membership.status,
              joined_at: membership.joined_at,
              left_at: membership.left_at,
              organisation: {
                id: membership.organisation.id,
                name: membership.organisation.name,
                slug: membership.organisation.slug,
                status: membership.organisation.status
              }
            }
          end : [],
          group_memberships: account ? account.group_memberships.includes(group: :organisation).order(:id).map do |membership|
            group = membership.group
            {
              id: membership.id,
              account_id: membership.account_id,
              group_id: membership.group_id,
              role: membership.role,
              status: membership.status,
              joined_at: membership.joined_at,
              left_at: membership.left_at,
              group: {
                id: group.id,
                name: group.name,
                slug: group.slug,
                status: group.status,
                organisation: group.organisation && {
                  id: group.organisation.id,
                  name: group.organisation.name,
                  slug: group.organisation.slug
                }
              }
            }
          end : []
        }
        if Current.impersonating? && (admin = Current.real_user)
          payload[:impersonating] = true
          payload[:real_admin] = { id: admin.id, name: admin.name, email_address: admin.email_address }
        end
        render json: payload
      end
    end
  end
end
