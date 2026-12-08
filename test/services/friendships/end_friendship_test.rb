require "test_helper"

class Friendships::EndFriendshipTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "either friend can end accepted friendship" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)

    Friendships::EndFriendship.new(friendship, actor: @alice).call
    assert_equal "ended", friendship.reload.status
    assert_not_nil friendship.ended_at
  end

  test "recipient can also end friendship" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)

    Friendships::EndFriendship.new(friendship, actor: @bruno).call
    assert_equal "ended", friendship.reload.status
  end

  test "non-friend cannot end" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    carol = accounts(:three)

    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::EndFriendship.new(friendship, actor: carol).call
    end
  end

  test "cannot end non-accepted friendship" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno)

    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::EndFriendship.new(friendship, actor: @alice).call
    end
  end
end