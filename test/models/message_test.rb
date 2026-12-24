require "test_helper"

# Domain rules for private messages (IDENTITY-291).
class MessageTest < ActiveSupport::TestCase
  setup do
    @conversation = conversations(:alice_bruno)
  end

  test "body is required and bounded" do
    assert_not Message.new(conversation: @conversation, sender: accounts(:one), body: "   ").valid?
    assert_not Message.new(conversation: @conversation, sender: accounts(:one), body: "x" * 4_001).valid?
    assert Message.new(conversation: @conversation, sender: accounts(:one), body: "x" * 4_000).valid?
  end

  test "visible excludes soft-deleted messages and ordered is chronological" do
    assert_equal [ messages(:hello_from_alice).id, messages(:reply_from_bruno).id ],
                 @conversation.messages.ordered.map(&:id)

    messages(:hello_from_alice).update!(deleted_at: Time.current)
    assert_equal [ messages(:reply_from_bruno).id ], @conversation.messages.visible.map(&:id)
  end

  test "the database enforces the body length limit" do
    assert_raises(ActiveRecord::StatementInvalid) do
      Message.new(conversation: @conversation, sender: accounts(:one), body: "x" * 4_001)
             .save(validate: false)
    end
  end

  test "as_payload hides the body of a soft-deleted message but keeps it placeable" do
    deleted = messages(:hello_from_alice)
    deleted.update!(deleted_at: Time.current)

    payload = deleted.as_payload
    assert_nil payload[:body]
    assert payload[:deleted]
    assert_equal deleted.id, payload[:id]
  end

  test "as_payload exposes sender identity and edit state" do
    payload = messages(:reply_from_bruno).as_payload

    assert_equal accounts(:two).id, payload[:sender][:id]
    assert_not payload[:edited]
    assert_equal "Yes, Saturday 9am works.", payload[:body]
  end
end
