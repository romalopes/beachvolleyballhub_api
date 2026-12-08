require "test_helper"

class AccountFollows::CreateTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "creates a follow relationship" do
    follow = AccountFollows::Create.new(follower: @alice, followed: @bruno).call
    assert follow.persisted?
    assert_equal @alice.id, follow.follower_account_id
    assert_equal @bruno.id, follow.followed_account_id
    assert_nil follow.silenced_at
  end

  test "fails for self follow" do
    assert_raises(ActiveRecord::RecordInvalid) do
      AccountFollows::Create.new(follower: @alice, followed: @alice).call
    end
  end

  test "fails when blocked" do
    AccountBlock.create!(blocker_account: @bruno, blocked_account: @alice)
    assert_raises(ActiveRecord::RecordInvalid) do
      AccountFollows::Create.new(follower: @alice, followed: @bruno).call
    end
  end

  test "fails when already following" do
    AccountFollow.create!(follower_account: @alice, followed_account: @bruno)
    assert_raises(ActiveRecord::RecordInvalid) do
      AccountFollows::Create.new(follower: @alice, followed: @bruno).call
    end
  end
end