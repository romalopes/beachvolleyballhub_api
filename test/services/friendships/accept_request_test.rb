require "test_helper"

class Friendships::AcceptRequestTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "recipient can accept pending request" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    Friendships::AcceptRequest.new(friendship, actor: @bruno).call

    assert_equal "accepted", friendship.reload.status
    assert_not_nil friendship.responded_at
  end

  test "requester cannot accept" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::AcceptRequest.new(friendship, actor: @alice).call
    end
  end

  test "cannot accept non-pending request" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)
    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::AcceptRequest.new(friendship, actor: @bruno).call
    end
  end

  test "cannot accept when blocked" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    AccountBlock.create!(blocker_account: @alice, blocked_account: @bruno)
    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::AcceptRequest.new(friendship, actor: @bruno).call
    end
  end
end