module Api
  module V1
    # The Organisation-owned half of the Playing Availability Timetable feature
    # (IDENTITY-293): listing an organisation's schedules and creating one.
    #
    # Per the approved decisions, any active member of the organisation may
    # create a schedule for it, and all active organisation members can read
    # and respond. Everybody else gets the hidden-record 404. Site oversight
    # (curator/admin) may read and create anywhere.
    class OrganisationPlayingSchedulesController < ApplicationController
      include PlayingSchedulesApi
      include PlayingSchedulesPayloads

      before_action :require_authentication
      before_action :set_organisation
      before_action :authorize_organisation_access!, only: %i[index create]

      def index
        schedules = @organisation.playing_schedules.ordered

        render json: {
          playing_schedules: schedules.map { |schedule| playing_schedule_summary(schedule) }
        }
      end

      def create
        schedule = PlayingSchedule.new(playing_schedule_params)
        schedule.organisation = @organisation
        schedule.created_by_account = playing_schedule_account

        if schedule.save
          render json: { playing_schedule: playing_schedule_summary(schedule) }, status: :created
        else
          render json: { errors: schedule.errors.full_messages }, status: :unprocessable_entity
        end
      end

      private

      def set_organisation
        @organisation = Organisation.find_by(id: params[:organisation_id]) ||
                        Organisation.find_by!(slug: params[:organisation_id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Organisation not found" }, status: :not_found
      end

      # One gate for both actions: active membership (through any linked
      # subject) or site oversight — the same eligibility the responses use.
      def authorize_organisation_access!
        return if playing_schedule_oversight?
        return if OrganisationMembership.active.for_user_subjects(Current.user)
                                        .where(organisation_id: @organisation.id).exists?

        render json: { error: "Not found" }, status: :not_found
      end

      def playing_schedule_params
        params.require(:playing_schedule).permit(
          :title, :description, :starts_on, :open_until_date, :max_participants,
          :timezone, :slot_minutes, :window_starts_at, :window_ends_at
        )
      end
    end
  end
end
