require "test_helper"

class AccountFollows::SilenceTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "silence sets silenced_at on the follow" do
    follow = AccountFollow.create!(follower_account: @bruno, followed_account: @alice)
    AccountFollows::Silence.new(followed: @alice, follower: @bruno).call

    assert_not_nil follow.reload.silenced_at
  end
end