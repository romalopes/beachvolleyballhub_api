module Api
  module V1
    # Member actions on a single Playing Schedule (IDENTITY-293): the weekly
    # grid read, metadata/cap edits, close/reopen, and the caller's own
    # availability write (put) and withdrawal (delete).
    #
    # The availability write goes through PlayingScheduleAvailabilities, which
    # is where the approved capacity rule is enforced on the server: the cap
    # check runs inside a row lock on the schedule, so concurrent submissions
    # for the last place cannot overbook — the first transaction to commit
    # wins and the loser receives the same clear "schedule is full" error.
    class PlayingSchedulesController < ApplicationController
      include PlayingSchedulesApi
      include PlayingSchedulesPayloads

      before_action :require_authentication
      before_action :set_playing_schedule,
                    only: %i[show update close reopen set_availability withdraw_availability]
      before_action :authorize_playing_schedule_reader!, only: %i[show set_availability withdraw_availability]
      before_action :authorize_playing_schedule_manager!, only: %i[update close reopen]
      before_action :require_playing_schedule_account!, only: %i[set_availability withdraw_availability]

      def show
        week = parse_playing_schedule_week!
        return if performed?

        render json: { playing_schedule: playing_schedule_week_payload(@playing_schedule, week) }
      end

      def update
        # The grid settings (slots, window, timezone, first week) may change
        # only while nobody has answered, and a closed schedule is read-only
        # for members — managers may still correct its metadata.
        if @playing_schedule.slot_settings_locked? && slot_settings_being_changed?
          return render json: { errors: [ "The grid settings can no longer be changed once members have responded." ] },
                        status: :unprocessable_entity
        end

        if @playing_schedule.update(playing_schedule_params)
          render json: { playing_schedule: playing_schedule_summary(@playing_schedule.reload) }
        else
          render json: { errors: @playing_schedule.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def close
        @playing_schedule.update!(status: "closed")
        render json: { playing_schedule: playing_schedule_summary(@playing_schedule.reload) }
      end

      def reopen
        @playing_schedule.update!(status: "open")
        render json: { playing_schedule: playing_schedule_summary(@playing_schedule.reload) }
      end

      # Replaces the caller's availability for the requested week. Repeated
      # submissions are idempotent. Rejections:
      #   * 422 "Schedule is closed" — lifecycle, not identity;
      #   * 422 schedule_full — the cap was reached and the caller is not yet a
      #     participant (withdrawal by a participant frees places for others);
      #   * 422 invalid slot — the client invented a slot the grid does not
      #     define.
      def set_availability
        if @playing_schedule.closed?
          return render json: { errors: [ "Schedule is closed" ] }, status: :unprocessable_entity
        end

        week = parse_playing_schedule_week!
        return if performed?

        @playing_schedule = PlayingScheduleAvailabilities.set_for_week!(
          playing_schedule: @playing_schedule,
          account: playing_schedule_account,
          week_start: week,
          slots: availability_slots_params
        )

        render json: { playing_schedule: playing_schedule_week_payload(@playing_schedule, week) }
      rescue PlayingScheduleAvailabilities::CapReached => e
        render json: {
          errors: [ e.message ],
          error_code: "schedule_full",
          participants_count: e.participant_count,
          max_participants: e.max_participants
        }, status: :unprocessable_entity
      rescue PlayingScheduleAvailabilities::InvalidSlot => e
        render json: { errors: [ e.message ] }, status: :unprocessable_entity
      end

      # Withdrawal is never refused for a member while the schedule is open:
      # removing the last record is exactly what frees a participant place
      # (plan §4.4). A closed schedule refuses changes entirely.
      def withdraw_availability
        if @playing_schedule.closed?
          return render json: { errors: [ "Schedule is closed" ] }, status: :unprocessable_entity
        end

        week = parse_playing_schedule_week!
        return if performed?

        PlayingScheduleAvailabilities.withdraw_week!(
          playing_schedule: @playing_schedule,
          account: playing_schedule_account,
          week_start: week
        )

        render json: { playing_schedule: playing_schedule_week_payload(@playing_schedule, week) }
      end

      private

      def set_playing_schedule
        @playing_schedule = PlayingSchedule.find_by(id: params[:id])
        return if @playing_schedule

        render json: { error: "Not found" }, status: :not_found
      end

      def playing_schedule_params
        params.require(:playing_schedule).permit(
          :title, :description, :open_until_date, :max_participants
        )
      end

      def slot_settings_being_changed?
        keys = params[:playing_schedule].permit(*PlayingSchedulesApi::SLOT_SETTING_KEYS)
        SLOT_SETTING_KEYS.any? { |key| keys[key].present? }
      end
    end
  end
end
