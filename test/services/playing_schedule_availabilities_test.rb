require "test_helper"

# PlayingScheduleAvailabilities (IDENTITY-293): the weekly replace, grid
# validation, idempotency, and the sequential side of the capacity rule. The
# concurrent last-place race is covered in its own non-transactional test.
class PlayingScheduleAvailabilitiesTest < ActiveSupport::TestCase
  setup do
    @monday = PlayingSchedule.week_start_for(Date.current)
    @schedule = PlayingSchedule.create!(
      group: groups(:u19_squad),
      created_by_account: accounts(:two),
      title: "Weekly pick-up",
      starts_on: @monday,
      max_participants: 2
    )
    @member = accounts(:one)
    @owner = accounts(:two)
  end

  test "replacing a week is idempotent and inserts only grid slots" do
    slots = @schedule.week_slots(@monday).first(2)

    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: @member, week_start: @monday, slots: slots
    )
    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: @member, week_start: @monday, slots: slots
    )

    assert_equal 2, @schedule.playing_availabilities.where(account_id: @member.id).count
    assert_equal 1, @schedule.participants_count
  end

  test "submitting a slot the grid does not define is refused" do
    invented = { slot_date: @monday + 3, starts_at: Time.utc(2026, 1, 1, 3, 0) }

    error = assert_raises(PlayingScheduleAvailabilities::InvalidSlot) do
      PlayingScheduleAvailabilities.set_for_week!(
        playing_schedule: @schedule, account: @member,
        week_start: @monday, slots: [ invented ]
      )
    end

    assert_includes error.message, "not part of this schedule"
    assert_equal 0, PlayingAvailability.count
  end

  test "a new participant is refused with CapReached when the schedule is full" do
    grid = @schedule.week_slots(@monday).first(1)
    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: @owner, week_start: @monday, slots: grid
    )
    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: @member, week_start: @monday, slots: grid
    )
    assert_equal 2, @schedule.participants_count

    newcomer = create_account!(first_name: "Late")
    error = assert_raises(PlayingScheduleAvailabilities::CapReached) do
      PlayingScheduleAvailabilities.set_for_week!(
        playing_schedule: @schedule, account: newcomer, week_start: @monday, slots: grid
      )
    end

    assert_equal "Schedule is full (2 / 2 participants)", error.message
    assert_equal 2, @schedule.participants_count
  end

  test "an existing participant can still edit while the schedule is full" do
    grid = @schedule.week_slots(@monday).first(2)
    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: @owner, week_start: @monday, slots: grid
    )
    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: @member, week_start: @monday, slots: grid.first(1)
    )
    assert @schedule.full?

    # The member is a participant: re-shaping their own week must not hit the cap.
    assert_nothing_raised do
      PlayingScheduleAvailabilities.set_for_week!(
        playing_schedule: @schedule, account: @member, week_start: @monday, slots: grid
      )
    end
    assert_equal 2, @schedule.playing_availabilities.where(account_id: @member.id).count
  end

  test "withdrawing the last record frees a place immediately" do
    grid = @schedule.week_slots(@monday).first(1)
    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: @owner, week_start: @monday, slots: grid
    )
    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: @member, week_start: @monday, slots: grid
    )

    PlayingScheduleAvailabilities.withdraw_week!(
      playing_schedule: @schedule, account: @member, week_start: @monday
    )
    assert_equal 1, @schedule.participants_count
    assert_not @schedule.full?

    newcomer = create_account!(first_name: "Freed")
    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: newcomer, week_start: @monday, slots: grid
    )
    assert_equal 2, @schedule.participants_count
  end

  test "an empty submission withdraws only that week" do
    next_week = @monday + 7
    grid = @schedule.week_slots(@monday).first(1)
    next_grid = @schedule.week_slots(next_week).first(1)
    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: @member, week_start: @monday, slots: grid
    )
    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: @member, week_start: next_week, slots: next_grid
    )

    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: @member, week_start: @monday, slots: []
    )

    assert_equal 0, @schedule.playing_availabilities.where(slot_date: @monday..@monday + 6).count
    assert_equal 1, @schedule.playing_availabilities.where(account_id: @member.id).count
    assert @schedule.participated_by?(@member) # next week keeps them a participant
  end

  test "availability is always account-keyed and never profile-keyed" do
    grid = @schedule.week_slots(@monday).first(1)
    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: @schedule, account: @member, week_start: @monday, slots: grid
    )

    row = @schedule.playing_availabilities.sole
    assert_equal @member.id, row.account_id
    assert_not_nil row.ends_at
    assert row.ends_at > row.starts_at
  end
end
