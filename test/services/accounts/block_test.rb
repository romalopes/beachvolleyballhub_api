require "test_helper"

class Accounts::BlockTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "creates a block row" do
    Accounts::Block.new(blocker: @alice, blocked: @bruno).call

    assert AccountBlock.blocked_between?(@alice, @bruno)
  end

  test "fails for self block" do
    assert_raises(ActiveRecord::RecordInvalid) do
      Accounts::Block.new(blocker: @alice, blocked: @alice).call
    end
  end

  test "fails when already blocked" do
    AccountBlock.create!(blocker_account: @alice, blocked_account: @bruno)
    assert_raises(ActiveRecord::RecordInvalid) do
      Accounts::Block.new(blocker: @alice, blocked: @bruno).call
    end
  end

  test "ends accepted friendship" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)
    Accounts::Block.new(blocker: @alice, blocked: @bruno).call

    friendship = Friendship.active_between(@alice, @bruno).accepted.first
    assert_nil friendship
  end

  test "cancels pending requests in both directions" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    Accounts::Block.new(blocker: @alice, blocked: @bruno).call

    assert_not Friendship.active_between(@alice, @bruno).exists?
  end

  test "removes follows in both directions" do
    AccountFollow.create!(follower_account: @alice, followed_account: @bruno)
    AccountFollow.create!(follower_account: @bruno, followed_account: @alice)
    Accounts::Block.new(blocker: @alice, blocked: @bruno).call

    assert_not @alice.following?(@bruno)
    assert_not @bruno.following?(@alice)
  end

  test "sets metadata on cancelled/ended relationships" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    Accounts::Block.new(blocker: @alice, blocked: @bruno).call

    cancelled = Friendship.between(@alice, @bruno).where(status: "cancelled").first
    assert_equal "blocked", cancelled.metadata["reason"]
  end
end