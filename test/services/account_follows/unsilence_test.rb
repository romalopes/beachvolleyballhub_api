require "test_helper"

class AccountFollows::UnsilenceTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "unsilence clears silenced_at on the follow" do
    follow = AccountFollow.create!(follower_account: @bruno, followed_account: @alice, silenced_at: Time.current)
    AccountFollows::Unsilence.new(followed: @alice, follower: @bruno).call

    assert_nil follow.reload.silenced_at
  end
end