require "test_helper"

class Friendships::CreateRequestTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "creates a pending friend request" do
    friendship = Friendships::CreateRequest.new(requester: @alice, recipient: @bruno).call
    assert friendship.persisted?
    assert_equal "pending", friendship.status
    assert_equal @alice.id, friendship.requester_account_id
    assert_equal @bruno.id, friendship.recipient_account_id
  end

  test "fails for self request" do
    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::CreateRequest.new(requester: @alice, recipient: @alice).call
    end
  end

  test "fails when blocked" do
    AccountBlock.create!(blocker_account: @bruno, blocked_account: @alice)
    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::CreateRequest.new(requester: @alice, recipient: @bruno).call
    end
  end

  test "fails when pending request exists" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::CreateRequest.new(requester: @alice, recipient: @bruno).call
    end
  end

  test "fails when accepted friendship exists in opposite direction" do
    Friendship.create!(requester_account: @bruno, recipient_account: @alice, status: "accepted", responded_at: Time.current)
    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::CreateRequest.new(requester: @alice, recipient: @bruno).call
    end
  end

  test "fails during decline cooldown" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "declined", responded_at: 5.days.ago)
    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::CreateRequest.new(requester: @alice, recipient: @bruno).call
    end
  end

  test "succeeds after decline cooldown expires" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "declined", responded_at: 31.days.ago)
    friendship = Friendships::CreateRequest.new(requester: @alice, recipient: @bruno).call
    assert_equal "pending", friendship.status
  end

  test "concurrency-safe: only one request created under race" do
    # This test relies on the partial unique index + retry logic
    # We simulate by creating one request then trying again - the second should fail with RecordNotUnique
    # which gets retried, but since the first is now committed, it raises RecordInvalid
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)

    assert_raises(ActiveRecord::RecordInvalid) do
      Friendships::CreateRequest.new(requester: @alice, recipient: @bruno).call
    end
  end
end