require "test_helper"

class Friendships::CancelRequestTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "requester can cancel pending request" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    Friendships::CancelRequest.new(friendship, actor: @alice).call

    assert_equal "cancelled", friendship.reload.status
    assert_not_nil friendship.responded_at
  end

  test "recipient cannot cancel" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::CancelRequest.new(friendship, actor: @bruno).call
    end
  end

  test "cannot cancel non-pending request" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)
    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::CancelRequest.new(friendship, actor: @alice).call
    end
  end
end