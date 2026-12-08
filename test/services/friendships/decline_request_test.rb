require "test_helper"

class Friendships::DeclineRequestTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "recipient can decline pending request" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    Friendships::DeclineRequest.new(friendship, actor: @bruno).call

    assert_equal "declined", friendship.reload.status
    assert_not_nil friendship.responded_at
  end

  test "requester cannot decline" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::DeclineRequest.new(friendship, actor: @alice).call
    end
  end

  test "cannot decline non-pending request" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)
    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::DeclineRequest.new(friendship, actor: @bruno).call
    end
  end
end