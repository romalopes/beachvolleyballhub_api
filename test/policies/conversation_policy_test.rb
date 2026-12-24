require "test_helper"

# Authorization rules for private conversations (IDENTITY-291 Phase 1).
#
# Pinned here: only the two participants can read or act on a conversation, and
# starting one needs an authenticated account. The recipient-side rules (block,
# self) are Conversations::Start's job and are covered in its own test.
class ConversationPolicyTest < ActiveSupport::TestCase
  setup do
    @conversation = conversations(:alice_bruno)
    @outsider = create_account!(first_name: "Outsider")
  end

  test "participants may show, update and mark read" do
    [ accounts(:one), accounts(:two) ].each do |account|
      policy = ConversationPolicy.new(account.user, @conversation)

      assert policy.show?
      assert policy.update?
      assert policy.mark_read?
      assert policy.send_message?
      assert policy.archive?
    end
  end

  test "a third account is denied every action" do
    policy = ConversationPolicy.new(@outsider.user, @conversation)

    assert_not policy.show?
    assert_not policy.update?
    assert_not policy.mark_read?
    assert_not policy.send_message?
  end

  test "anonymous visitors are denied" do
    policy = ConversationPolicy.new(nil, @conversation)

    assert_not policy.show?
    assert_not policy.create?
  end

  test "create? needs an account, which every fixture account user has" do
    assert ConversationPolicy.new(accounts(:one).user, Conversation).create?
    assert_not ConversationPolicy.new(users(:one), Conversation).create?
  end

  test "the scope returns only conversations the account participates in" do
    scope = ConversationPolicy::Scope.new(accounts(:one).user, Conversation).resolve

    assert_includes scope.map(&:id), @conversation.id

    outsider_scope = ConversationPolicy::Scope.new(@outsider.user, Conversation).resolve
    assert_not_includes outsider_scope.map(&:id), @conversation.id

    assert_equal 0, ConversationPolicy::Scope.new(nil, Conversation).resolve.count
  end
end
