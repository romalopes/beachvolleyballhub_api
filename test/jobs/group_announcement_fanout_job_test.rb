require "test_helper"

# GroupAnnouncementFanoutJob (IDENTITY-291 Phase 3/5): membership-aware,
# idempotent notification fan-out.
class GroupAnnouncementFanoutJobTest < ActiveSupport::TestCase
  setup do
    # u19_squad: accounts(:two) owns it; accounts(:one) is an active member.
    @announcement = group_announcements(:u19_training_change)
    @group = @announcement.group
    @owner = accounts(:two)
    @member = accounts(:one)
  end

  test "notifies the current active members, not the author" do
    assert_difference "Notification.count", 1 do
      GroupAnnouncementFanoutJob.perform_now(@announcement.id)
    end

    notification = Notification.last
    assert_equal @member.id, notification.account_id
    assert_equal "group.announcement", notification.event_type
    assert_equal "group:#{@group.id}:announcement:#{@announcement.id}", notification.event_key
    assert_equal @owner.id, notification.actor_account_id
  end

  test "a member who left before delivery is never notified" do
    membership = @group.group_memberships.active.find_by(account_id: @member.id)
    membership.end_membership!

    assert_difference "Notification.count", 0 do
      GroupAnnouncementFanoutJob.perform_now(@announcement.id)
    end
  end

  test "recipients are resolved at delivery time, honouring a join before the job runs" do
    newcomer = create_account!(first_name: "Newcomer")
    @group.group_memberships.create!(account: newcomer, status: "active", joined_at: Time.current)

    GroupAnnouncementFanoutJob.perform_now(@announcement.id)

    assert newcomer.notifications.exists?(event_key: "group:#{@group.id}:announcement:#{@announcement.id}")
  end

  test "a profile-keyed member resolves to its claimed account without duplicates" do
    # sydney_club_squad holds an accountless PlayerProfile row. When that
    # profile is later claimed by an account, the roster row keeps one subject;
    # the fan-out must notify the claimed account exactly once.
    squad = groups(:sydney_club_squad)
    membership = squad.group_memberships.find_by(memberable: player_profiles(:pedro_player))
    membership.update!(account: accounts(:three))

    announcement = GroupAnnouncements::Publish.new(group: squad, author: accounts(:two), body: "claim test").call
    GroupAnnouncementFanoutJob.perform_now(announcement.id)

    notifications = accounts(:three).notifications
                                    .where(event_key: "group:#{squad.id}:announcement:#{announcement.id}")
    assert_equal 1, notifications.count
  end

  test "re-running the job does not duplicate notifications" do
    GroupAnnouncementFanoutJob.perform_now(@announcement.id)
    first_count = Notification.count

    GroupAnnouncementFanoutJob.perform_now(@announcement.id)

    assert_equal first_count, Notification.count
  end

  test "a deleted announcement fans out to nobody" do
    @announcement.update!(deleted_at: Time.current)

    assert_difference "Notification.count", 0 do
      GroupAnnouncementFanoutJob.perform_now(@announcement.id)
    end
  end

  test "an unknown announcement id is a quiet no-op" do
    assert_nothing_raised do
      GroupAnnouncementFanoutJob.perform_now(-1)
    end
  end
end
