require "test_helper"

# Authorization rules for a single message (IDENTITY-291 Phase 1).
#
# Pinned here: reading follows the conversation's participant rule; editing and
# soft-deleting belong to the sender alone — a participant who merely received
# the message cannot rewrite it.
class MessagePolicyTest < ActiveSupport::TestCase
  setup do
    @message = messages(:hello_from_alice) # sent by accounts(:one) to accounts(:two)
    @outsider = create_account!(first_name: "Outsider")
  end

  test "participants may read the message" do
    [ accounts(:one), accounts(:two) ].each do |account|
      assert MessagePolicy.new(account.user, @message).show?
    end
  end

  test "only the sender may edit or delete" do
    assert MessagePolicy.new(accounts(:one).user, @message).update?
    assert MessagePolicy.new(accounts(:one).user, @message).destroy?

    assert_not MessagePolicy.new(accounts(:two).user, @message).update?
    assert_not MessagePolicy.new(accounts(:two).user, @message).destroy?
  end

  test "an outsider is denied everything" do
    policy = MessagePolicy.new(@outsider.user, @message)

    assert_not policy.show?
    assert_not policy.update?
    assert_not policy.destroy?
  end
end
