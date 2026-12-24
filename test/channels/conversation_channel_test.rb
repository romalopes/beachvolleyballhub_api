require "test_helper"

# Subscription authorization for the conversation stream (IDENTITY-291 Phase 5).
#
# The channel is the WebSocket security boundary: only the two participants may
# stream a conversation, so a guessed id from a third account is rejected
# before anything is streamed.
class ConversationChannelTest < ActionCable::Channel::TestCase
  test "a participant subscribes and streams the conversation" do
    conversation = conversations(:alice_bruno)

    stub_connection current_user: accounts(:one).user
    subscribe(conversation_id: conversation.id)

    assert subscription.confirmed?
    assert_has_stream "conversation:#{conversation.id}"
  end

  test "a non-participant is rejected" do
    outsider = create_account!(first_name: "Outsider")

    stub_connection current_user: outsider.user
    subscribe(conversation_id: conversations(:alice_bruno).id)

    assert subscription.rejected?
  end

  test "an unknown conversation id is rejected" do
    stub_connection current_user: accounts(:one).user
    subscribe(conversation_id: -1)

    assert subscription.rejected?
  end

  test "an unauthenticated connection is rejected" do
    stub_connection current_user: nil
    subscribe(conversation_id: conversations(:alice_bruno).id)

    assert subscription.rejected?
  end
end
