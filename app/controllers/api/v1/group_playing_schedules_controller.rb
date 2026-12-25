module Api
  module V1
    # The Group-owned half of the Playing Availability Timetable feature
    # (IDENTITY-293): listing a group's schedules and creating one.
    #
    # Per the approved decisions, any active member of the group may create a
    # schedule for it, and reading is membership-scoped — everybody else gets
    # the hidden-record 404, including for private groups. Site oversight
    # (curator/admin) may read and create anywhere.
    class GroupPlayingSchedulesController < ApplicationController
      include PlayingSchedulesApi
      include PlayingSchedulesPayloads

      before_action :require_authentication
      before_action :set_group
      before_action :authorize_group_access!, only: %i[index create]

      def index
        schedules = @group.playing_schedules.ordered

        render json: {
          playing_schedules: schedules.map { |schedule| playing_schedule_summary(schedule) }
        }
      end

      def create
        schedule = PlayingSchedule.new(playing_schedule_params)
        schedule.group = @group
        schedule.created_by_account = playing_schedule_account

        if schedule.save
          render json: { playing_schedule: playing_schedule_summary(schedule) }, status: :created
        else
          render json: { errors: schedule.errors.full_messages }, status: :unprocessable_entity
        end
      end

      private

      def set_group
        @group = Group.find_by(id: params[:group_id]) || Group.find_by!(slug: params[:group_id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Group not found" }, status: :not_found
      end

      # One gate for both actions: active membership (through any linked
      # subject) or site oversight. Creating and reading a group's schedule
      # catalogue follow the same approved rule.
      def authorize_group_access!
        return if playing_schedule_oversight?
        return if GroupMembership.active.for_user_subjects(Current.user)
                                 .where(group_id: @group.id).exists?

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
