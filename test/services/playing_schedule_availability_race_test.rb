require "test_helper"

# The approved "last place" rule under real concurrency (plan §4.4): two
# members racing for the schedule's final participant place must be serialised
# by the schedule's row lock — the first transaction to commit wins, the loser
# receives CapReached, and no overbooking is possible.
#
# Non-transactional like the other concurrency tests, so both threads see
# committed data on separate connections.
class PlayingScheduleAvailabilityRaceTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  test "two members racing for the last place cannot overbook the schedule" do
    monday = PlayingSchedule.week_start_for(Date.current)
    schedule = PlayingSchedule.create!(
      group: groups(:u19_squad),
      created_by_account: accounts(:two),
      title: "Race for the last place",
      starts_on: monday,
      max_participants: 1
    )
    racer_a = create_account!(first_name: "RacerA")
    racer_b = create_account!(first_name: "RacerB")
    slot = schedule.week_slots(monday).first

    locked = Queue.new
    outcomes = Queue.new

    # Racer A takes the schedule's row lock and holds it until Racer B has
    # committed to its own write attempt; A then inserts and commits.
    holder = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        held = PlayingSchedule.find(schedule.id)
        held.transaction do
          held.lock!
          locked << true
          sleep(0.3)
          PlayingScheduleAvailabilities.set_for_week!(
            playing_schedule: held, account: racer_a, week_start: monday,
            slots: [ { slot_date: slot[:slot_date], starts_at: slot[:starts_at] } ]
          )
          outcomes << :won
        end
      end
    end

    locked.pop
    racer = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        blocked = PlayingSchedule.find(schedule.id)
        begin
          PlayingScheduleAvailabilities.set_for_week!(
            playing_schedule: blocked, account: racer_b, week_start: monday,
            slots: [ { slot_date: slot[:slot_date], starts_at: slot[:starts_at] } ]
          )
          outcomes << :overbooked
        rescue PlayingScheduleAvailabilities::CapReached
          outcomes << :rejected
        end
      end
    end

    holder.join
    racer.join

    results = 2.times.map { outcomes.pop }
    assert_equal [ :rejected, :won ], results.sort
    assert_equal 1, schedule.reload.participants_count
    assert_equal [ racer_a.id ], schedule.playing_availabilities.map(&:account_id).uniq
    assert schedule.full?
  ensure
    if schedule&.persisted?
      PlayingAvailability.where(playing_schedule_id: schedule.id).delete_all
      schedule.destroy
    end
    [ racer_a, racer_b ].each do |account|
      next unless account&.persisted?

      GroupMembership.where(account_id: account.id).delete_all
      account.user&.destroy
      account.destroy
    end
  end

  test "a place freed by a withdrawal is taken by the next writer" do
    monday = PlayingSchedule.week_start_for(Date.current)
    schedule = PlayingSchedule.create!(
      group: groups(:u19_squad),
      created_by_account: accounts(:two),
      title: "Freed place",
      starts_on: monday,
      max_participants: 1
    )
    slot = schedule.week_slots(monday).first
    occupant = create_account!(first_name: "Occupant")

    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: schedule, account: occupant, week_start: monday,
      slots: [ { slot_date: slot[:slot_date], starts_at: slot[:starts_at] } ]
    )
    assert schedule.full?

    PlayingScheduleAvailabilities.withdraw_week!(
      playing_schedule: schedule, account: occupant, week_start: monday
    )

    newcomer = create_account!(first_name: "Newcomer")
    PlayingScheduleAvailabilities.set_for_week!(
      playing_schedule: schedule, account: newcomer, week_start: monday,
      slots: [ { slot_date: slot[:slot_date], starts_at: slot[:starts_at] } ]
    )
    assert_equal 1, schedule.reload.participants_count
    assert_equal newcomer.id, schedule.playing_availabilities.sole.account_id
  ensure
    if schedule&.persisted?
      PlayingAvailability.where(playing_schedule_id: schedule.id).delete_all
      schedule.destroy
    end
    [ occupant, newcomer ].each do |account|
      next unless account&.persisted?

      GroupMembership.where(account_id: account.id).delete_all
      account.user&.destroy
      account.destroy
    end
  end
end
