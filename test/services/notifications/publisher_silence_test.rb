require "test_helper"

class Notifications::PublisherSilenceTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
    @carol = accounts(:three)

    # Bruno follows Alice (so Alice can silence Bruno's notifications to her)
    @follow = AccountFollow.create!(follower_account: @bruno, followed_account: @alice)

    # Carol also follows Alice
    @follow2 = AccountFollow.create!(follower_account: @carol, followed_account: @alice)
  end

  test "silence_actor suppresses notifications for silenced followers" do
    # Alice silences Bruno
    @alice.follower_relationships.find_by!(follower_account: @bruno).silence!

    results = Notifications::Publisher.publish(
      recipients: [@alice, @carol],
      event_type: "account.followed",
      event_key: "test:silence:1",
      title: "Test",
      message: "Test message",
      actor: @bruno,  # Bruno is the actor
      silence_actor: true
    )

    # Alice silenced Bruno, should not receive
    alice_result = results.find { |r| r.notification.account_id == @alice.id }
    assert_nil alice_result

    # Carol not silenced, should receive
    carol_result = results.find { |r| r.notification.account_id == @carol.id }
    assert_not_nil carol_result
    assert carol_result.created
  end

  test "silence_actor does not affect non-social event types" do
    @alice.follower_relationships.find_by!(follower_account: @bruno).silence!

    results = Notifications::Publisher.publish(
      recipients: [@alice, @carol],
      event_type: "training.cancelled",
      event_key: "test:silence:2",
      title: "Test",
      message: "Test message",
      actor: @bruno,
      silence_actor: true
    )

    # Both should receive non-social events
    alice_result = results.find { |r| r.notification.account_id == @alice.id }
    carol_result = results.find { |r| r.notification.account_id == @carol.id }
    assert_not_nil alice_result
    assert_not_nil carol_result
  end

  test "silence_actor only applies when explicitly enabled" do
    @alice.follower_relationships.find_by!(follower_account: @bruno).silence!

    results = Notifications::Publisher.publish(
      recipients: [@alice, @carol],
      event_type: "account.followed",
      event_key: "test:silence:3",
      title: "Test",
      message: "Test message",
      actor: @bruno
      # silence_actor: false (default)
    )

    alice_result = results.find { |r| r.notification.account_id == @alice.id }
    assert_not_nil alice_result  # Should receive because silence_actor not enabled
  end

  test "silence_actor has no effect when no actor" do
    @alice.follower_relationships.find_by!(follower_account: @bruno).silence!

    results = Notifications::Publisher.publish(
      recipients: [@alice, @carol],
      event_type: "account.followed",
      event_key: "test:silence:4",
      title: "Test",
      message: "Test message",
      actor: nil,
      silence_actor: true
    )

    alice_result = results.find { |r| r.notification.account_id == @alice.id }
    assert_not_nil alice_result  # No actor means no silencing
  end

  test "preference muting still works alongside silence_actor" do
    @carol.notification_preference ||= @carol.build_notification_preference
    @carol.notification_preference.update!(muted_event_types: ["account.followed"])

    @alice.follower_relationships.find_by!(follower_account: @bruno).silence!

    results = Notifications::Publisher.publish(
      recipients: [@alice, @carol],
      event_type: "account.followed",
      event_key: "test:silence:5",
      title: "Test",
      message: "Test message",
      actor: @bruno,
      silence_actor: true
    )

    alice_result = results.find { |r| r.notification.account_id == @alice.id }
    carol_result = results.find { |r| r.notification.account_id == @carol.id }
    assert_nil alice_result      # Silenced
    assert_nil carol_result      # Muted via preferences
  end
end