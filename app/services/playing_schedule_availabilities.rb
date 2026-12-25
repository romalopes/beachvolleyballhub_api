# The transactional write path for a member's availability on one weekly grid.
#
# The approved capacity rule (plan §4.4) is enforced here, on the server:
#
#   * a participant is an account holding at least one availability record on
#     the schedule;
#   * the schedule's optional `max_participants` caps how many distinct accounts
#     may participate — first come, first served;
#   * `with_lock` takes a row lock on the schedule, so two members racing for
#     the last place are serialised: the first transaction to commit wins, the
#     loser re-enters, recounts and receives `CapReached`. No overbooking is
#     possible;
#   * withdrawal (removing the caller's last record) frees a place immediately,
#     because the recount inside the next writer's lock sees it;
#   * an existing participant may always edit or remove their own slots — the
#     cap never strands somebody who is already in.
#
# The write is a *replace for one week*: the caller's rows inside the requested
# week are deleted and the submitted slots inserted, so a repeated request is
# idempotent rather than additive.
class PlayingScheduleAvailabilities
  class CapReached < StandardError
    attr_reader :participant_count, :max_participants

    def initialize(participant_count, max_participants)
      @participant_count = participant_count
      @max_participants = max_participants
      super("Schedule is full (#{participant_count} / #{max_participants} participants)")
    end
  end

  # The submitted slots did not match the schedule's own weekly grid.
  class InvalidSlot < StandardError; end

  class << self
    # Replaces `account`'s availability inside the week starting `week_start`
    # (a Monday, in the schedule's local calendar) with `slots` — an array of
    # `{ slot_date:, starts_at:, ends_at: }` whose instants must come from the
    # schedule's own grid. An empty `slots` withdraws the week.
    def set_for_week!(playing_schedule:, account:, week_start:, slots:)
      week_start = playing_schedule.normalized_week_start(week_start)
      dates = playing_schedule.week_dates(week_start)
      normalized = normalize_slots(playing_schedule, week_start, slots)

      playing_schedule.with_lock do
        replace_rows!(playing_schedule, account, dates, normalized)
      end

      playing_schedule.reload
    end

    # Removes the caller's availability for the requested week. No cap logic:
    # leaving can never be refused, and it is what frees a place.
    def withdraw_week!(playing_schedule:, account:, week_start:)
      week_start = playing_schedule.normalized_week_start(week_start)
      dates = playing_schedule.week_dates(week_start)

      playing_schedule.playing_availabilities
                      .where(account_id: account.id)
                      .within_dates(dates)
                      .delete_all

      playing_schedule.reload
    end

    private

    # Slots must be exactly the grid's slots — date and UTC instant both. This
    # is what keeps a client from writing an availability row the grid would
    # never display (or that a later DST change would orphan).
    def normalize_slots(playing_schedule, week_start, slots)
      grid = playing_schedule.week_slots(week_start)
      by_key = grid.index_by { |slot| [ slot[:slot_date], slot[:starts_at] ] }

      Array(slots).map do |slot|
        slot_date = parse_date(slot[:slot_date])
        starts_at = parse_time(slot[:starts_at])
        matched = by_key[[ slot_date, starts_at ]]
        raise InvalidSlot, "Slot #{slot_date} #{starts_at&.iso8601} is not part of this schedule" if matched.nil?

        matched
      end.uniq { |slot| [ slot[:slot_date], slot[:starts_at] ] }
    end

    def replace_rows!(playing_schedule, account, dates, slots)
      participant_already = playing_schedule.playing_availabilities
                                            .exists?(account_id: account.id)

      unless participant_already || slots.empty?
        enforce_cap!(playing_schedule)
      end

      playing_schedule.playing_availabilities
                      .where(account_id: account.id)
                      .within_dates(dates)
                      .delete_all

      slots.each do |slot|
        playing_schedule.playing_availabilities.create!(
          account: account,
          slot_date: slot[:slot_date],
          starts_at: slot[:starts_at],
          ends_at: slot[:ends_at]
        )
      end
    end

    # Runs strictly inside the schedule's row lock, after the recount that the
    # committing writer's data already reflects.
    def enforce_cap!(playing_schedule)
      cap = playing_schedule.max_participants
      return if cap.blank?

      current = playing_schedule.participants_count
      return if current < cap

      raise CapReached.new(current, cap)
    end

    def parse_date(value)
      Date.parse(value.to_s)
    rescue Date::Error
      raise InvalidSlot, "slot_date is not a valid date"
    end

    def parse_time(value)
      return value if value.is_a?(Time)
      return value.to_time if value.is_a?(DateTime)

      Time.zone.parse(value.to_s) || raise(InvalidSlot, "starts_at is not a valid timestamp")
    end
  end
end
