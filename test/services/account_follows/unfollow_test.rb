require "test_helper"

class AccountFollows::UnfollowTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "unfollow removes the follow relationship" do
    AccountFollow.create!(follower_account: @alice, followed_account: @bruno)
    AccountFollows::Unfollow.new(follower: @alice, followed: @bruno).call

    assert_not @alice.following?(@bruno)
  end
end