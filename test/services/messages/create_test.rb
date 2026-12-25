require "test_helper"

# Messages::Create (IDENTITY-291 Phase 1): participant rule, block rule,
# last_message_at stamping, and notification behaviour.
module Messages
  class CreateTest < ActiveSupport::TestCase
    setup do
      @conversation = conversations(:alice_bruno)
      @alice = accounts(:one)
      @bruno = accounts(:two)
      # Fixture rows bypass callbacks, so they carry no Sluggable slug. Real
      # accounts always have one (it is what /profiles/{slug} resolves); pin
      # them here so slug-based deep-links are assertable.
      @alice.update_columns(slug: "alice")
      @bruno.update_columns(slug: "bruno")
    end

    test "creates the message from the given sender and stamps last_message_at" do
      freeze_time do
        message = Messages::Create.new(conversation: @conversation, sender: @alice, body: "  Hi Bruno  ").call

        assert_equal "Hi Bruno", message.body
        assert_equal message.created_at.change(usec: 0), @conversation.reload.last_message_at.change(usec: 0)
      end
    end

    test "a non-participant cannot write into the conversation" do
      carol = create_account!(first_name: "Carol")

      error = assert_raises(ActiveRecord::RecordInvalid) do
        Messages::Create.new(conversation: @conversation, sender: carol, body: "sneak").call
      end

      assert_includes error.message, "You are not a participant of this conversation"
    end

    test "a block created mid-conversation stops new messages in both directions" do
      AccountBlock.create!(blocker_account: @bruno, blocked_account: @alice)

      error = assert_raises(ActiveRecord::RecordInvalid) do
        Messages::Create.new(conversation: @conversation, sender: @alice, body: "still here?").call
      end

      assert_includes error.message, "You cannot message this account"
      assert_equal 2, @conversation.messages.count
    end

    test "the other participant receives exactly one notification" do
      assert_difference "Notification.count", 1 do
        Messages::Create.new(conversation: @conversation, sender: @alice, body: "Hi again").call
      end

      notification = Notification.order(:id).last
      assert_equal @bruno.id, notification.account_id
      assert_equal "message.received", notification.event_type
      assert_equal "conversation:#{@conversation.id}:message:#{notification.notifiable_id}", notification.event_key
      assert_equal @alice.id, notification.actor_account_id
      # Deep-link by the sender's slug — the same slug /profiles/{slug} resolves —
      # so bell taps land on the slug-based conversation URL (IDENTITY-291).
      assert_equal "/messages/alice", notification.target_path
    end

    test "the sender is never notified about their own message" do
      before = @alice.notifications.count

      Messages::Create.new(conversation: @conversation, sender: @alice, body: "note to self-side").call

      assert_equal before, @alice.notifications.count
    end

    test "a muted preference receives no notification" do
      NotificationPreference.create!(account: @bruno, muted_event_types: [ "message.received" ])

      assert_difference "Notification.count", 0 do
        Messages::Create.new(conversation: @conversation, sender: @alice, body: "silent one").call
      end
    end

    test "a notification failure does not roll back the persisted message" do
      message = stub_singleton_method(Notifications::Publisher, :publish,
                                      ->(*) { raise StandardError, "push down" }) do
        Messages::Create.new(conversation: @conversation, sender: @alice, body: "persisted anyway").call
      end

      assert message.persisted?
      assert_equal "persisted anyway", message.body
    end
  end
end
