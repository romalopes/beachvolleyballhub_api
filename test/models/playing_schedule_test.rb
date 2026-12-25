require "test_helper"

# PlayingSchedule (IDENTITY-293): exactly-one-owner, grid derivation, and DST
# handling. The cap, locking and destroy behaviour live in part two of this
# file.
class PlayingScheduleTest < ActiveSupport::TestCase
  setup do
    @monday = Date.new(2026, 1, 5) # a Monday
    @schedule = PlayingSchedule.new(
      group: groups(:u19_squad),
      created_by_account: accounts(:two),
      title: "  Weekly pick-up  ",
      starts_on: @monday
    )
  end

  test "normalizes the title and defaults the grid settings" do
    @schedule.save!
    assert_equal "Weekly pick-up", @schedule.title
    assert_equal "open", @schedule.status
    assert_equal 60, @schedule.slot_minutes
    assert_equal "UTC", @schedule.timezone
    assert_equal 7, @schedule.window_starts_at.hour
    assert_equal 23, @schedule.window_ends_at.hour
    assert_nil @schedule.max_participants
  end

  test "a schedule must belong to exactly one group or one organisation" do
    assert @schedule.valid?

    @schedule.organisation = organisations(:sydney_club)
    assert_not @schedule.valid?
    assert @schedule.errors[:base].any? { |message| message.include?("exactly one") }

    @schedule.group = nil
    assert @schedule.valid?
  end

  test "the database rejects a schedule with both owners" do
    error = assert_raises(ActiveRecord::StatementInvalid) do
      # Insert past the model: the check constraint is the real guard.
      PlayingSchedule.connection.execute(
        "INSERT INTO playing_schedules (group_id, organisation_id, created_by_account_id, title, status, slot_minutes, window_starts_at, window_ends_at, starts_on, timezone, created_at, updated_at)
         VALUES (#{groups(:u19_squad).id}, #{organisations(:sydney_club).id}, #{accounts(:two).id}, 'both', 'open', 60, '07:00', '23:00', '#{@monday}', 'UTC', now(), now())"
      )
    end
    assert_match(/playing_schedules_single_owner/, error.message)
  end

  test "the week grid is Monday-first and derives UTC instants" do
    @schedule.update!(timezone: "Australia/Sydney")
    slots = @schedule.week_slots(@monday)

    assert_equal 112, slots.size # 7 days x 16 hourly slots in a 07:00-23:00 window
    assert_equal Date.new(2026, 1, 5), slots.first[:slot_date]
    # 07:00 AEDT (UTC+11 in January) is 20:00 the previous UTC day.
    assert_equal 20, slots.first[:starts_at].utc.hour
    # 22:00 local is the last slot; it starts at 11:00 UTC.
    assert_equal 11, slots.last[:starts_at].utc.hour
  end

  test "a DST transition week keeps the same local slots with shifted instants" do
    # Sydney leaves DST on 2026-04-05 (Sunday), so the week of Monday
    # 2026-03-30 spans two offsets: Monday-Saturday are AEDT (UTC+11) and the
    # Sunday is AEST (UTC+10). Same local slots, different instants.
    @schedule.update!(timezone: "Australia/Sydney", starts_on: Date.new(2026, 3, 30))
    slots = @schedule.week_slots(Date.new(2026, 3, 30))

    assert_equal 112, slots.size
    assert_equal 20, slots.first[:starts_at].utc.hour      # Mon 07:00 AEDT
    sunday = slots.select { |slot| slot[:slot_date] == Date.new(2026, 4, 5) }
    assert_equal 21, sunday.first[:starts_at].utc.hour     # Sun 07:00 AEST
  end

  test "slots whose wall-clock boundaries a DST spring-forward skips are omitted" do
    # Sydney enters DST on 2026-10-04 (Sunday) at 02:00 -> 03:00. In a
    # 01:00-05:00 window the 01:00-02:00 slot has no valid end instant and the
    # 02:00 slot has no start, so both are omitted; 03:00 and 04:00 survive.
    @schedule.update!(
      timezone: "Australia/Sydney",
      starts_on: Date.new(2026, 9, 28),
      window_starts_at: "01:00",
      window_ends_at: "05:00"
    )
    saturday = @schedule.slots_for_date(Date.new(2026, 10, 3))
    sunday = @schedule.slots_for_date(Date.new(2026, 10, 4))

    assert_equal [ 15, 16, 17, 18 ], saturday.map { |slot| slot[:starts_at].utc.hour }
    assert_equal [ 16, 17 ], sunday.map { |slot| slot[:starts_at].utc.hour }.sort
  end

  test "navigation never goes before the schedule's first week" do
    @schedule.starts_on = @monday
    assert_equal @monday, @schedule.normalized_week_start(Date.new(2025, 12, 1))
    assert_equal Date.new(2026, 1, 12), @schedule.normalized_week_start(Date.new(2026, 1, 15))
  end

  test "participants are distinct accounts and the cap makes it full" do
    @schedule.save!
    slot = @schedule.week_slots(@monday).first
    member = accounts(:one)
    owner = accounts(:two)

    PlayingAvailability.create!(playing_schedule: @schedule, account: member,
                                slot_date: slot[:slot_date], starts_at: slot[:starts_at], ends_at: slot[:ends_at])

    assert_equal 1, @schedule.participants_count
    assert @schedule.participated_by?(member)
    assert_not @schedule.participated_by?(owner)
    assert_not @schedule.full?

    @schedule.update!(max_participants: 1)
    assert @schedule.full?
  end

  test "the cap cannot be lowered below the current participant count" do
    @schedule.save!
    slot = @schedule.week_slots(@monday).first
    PlayingAvailability.create!(playing_schedule: @schedule, account: accounts(:one),
                                slot_date: slot[:slot_date], starts_at: slot[:starts_at], ends_at: slot[:ends_at])

    @schedule.max_participants = 1
    assert @schedule.valid?

    # A second participant joins; now lowering to 1 would strand somebody.
    PlayingAvailability.create!(playing_schedule: @schedule, account: accounts(:two),
                                slot_date: slot[:slot_date], starts_at: slot[:starts_at], ends_at: slot[:ends_at])
    @schedule.max_participants = 1
    assert_not @schedule.valid?
    assert @schedule.errors[:max_participants].any? { |m| m.include?("current participants (2)") }
  end

  test "grid settings lock once anybody has answered" do
    @schedule.save!
    assert_not @schedule.slot_settings_locked?

    slot = @schedule.week_slots(@monday).first
    PlayingAvailability.create!(playing_schedule: @schedule, account: accounts(:one),
                                slot_date: slot[:slot_date], starts_at: slot[:starts_at], ends_at: slot[:ends_at])
    assert @schedule.slot_settings_locked?
  end

  test "destroying the schedule removes its availability rows" do
    @schedule.save!
    slot = @schedule.week_slots(@monday).first
    PlayingAvailability.create!(playing_schedule: @schedule, account: accounts(:one),
                                slot_date: slot[:slot_date], starts_at: slot[:starts_at], ends_at: slot[:ends_at])

    assert_difference -> { PlayingAvailability.count }, -1 do
      @schedule.destroy!
    end
  end
end
