require "test_helper"

# Subscription authorization for the group announcement stream (IDENTITY-291
# Phase 5). Members and oversight may subscribe; outsiders are rejected.
class GroupAnnouncementChannelTest < ActionCable::Channel::TestCase
  test "an active member subscribes and streams the group" do
    group = groups(:u19_squad)

    stub_connection current_user: accounts(:one).user
    subscribe(group_id: group.id)

    assert subscription.confirmed?
    assert_has_stream "group:#{group.id}:announcements"
  end

  test "a non-member is rejected" do
    outsider = create_account!(first_name: "Outsider")

    stub_connection current_user: outsider.user
    subscribe(group_id: groups(:u19_squad).id)

    assert subscription.rejected?
  end

  test "an unknown group id is rejected" do
    stub_connection current_user: accounts(:one).user
    subscribe(group_id: -1)

    assert subscription.rejected?
  end
end
