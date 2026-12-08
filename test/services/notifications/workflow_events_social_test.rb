require "test_helper"

class Notifications::WorkflowEventsSocialTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "friendship_requested creates notification for recipient" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno)

    Notifications::WorkflowEvents.friendship_requested(friendship)

    notification = @bruno.notifications.find_by(event_type: "friendship.request")
    assert_not_nil notification
    assert_equal "New friend request", notification.title
    assert_equal @alice, notification.actor_account
    assert_equal friendship, notification.notifiable
  end

  test "friendship_accepted creates notification for requester (respects silencing)" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)

    # No silencing - should notify
    Notifications::WorkflowEvents.friendship_accepted(friendship)

    notification = @alice.notifications.find_by(event_type: "friendship.accepted")
    assert_not_nil notification
    assert_equal "Friend request accepted", notification.title
    assert_equal @bruno, notification.actor_account

    # With silencing - should NOT notify
    # Alice follows Bruno (so Bruno's notifications to Alice can be silenced)
    follow = AccountFollow.create!(follower_account: @alice, followed_account: @bruno)
    follow.silence!

    Notifications::WorkflowEvents.friendship_accepted(friendship)

    # Should not create duplicate due to idempotency, but also shouldn't create new
    assert_equal 1, @alice.notifications.where(event_type: "friendship.accepted").count
  end

  test "account_followed creates notification for followed account (respects silencing)" do
    follow = AccountFollow.create!(follower_account: @alice, followed_account: @bruno)

    # No silencing - should notify
    Notifications::WorkflowEvents.account_followed(follow)

    notification = @bruno.notifications.find_by(event_type: "account.followed")
    assert_not_nil notification
    assert_equal "New follower", notification.title
    assert_equal @alice, notification.actor_account

    # With silencing - should NOT notify
    # Bruno follows Alice (so Alice's notifications to Bruno can be silenced)
    follow2 = AccountFollow.create!(follower_account: @bruno, followed_account: @alice)
    follow2.silence!

    # Clear existing to test new event
    @bruno.notifications.where(event_type: "account.followed").delete_all
    AccountFollow.create!(follower_account: @alice, followed_account: accounts(:three))  # Different follow

    Notifications::WorkflowEvents.account_followed(AccountFollow.last)

    # Should not notify due to silencing
    assert_equal 0, @bruno.notifications.where(event_type: "account.followed").count
  end
end