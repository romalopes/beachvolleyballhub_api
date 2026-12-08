require "test_helper"

class Accounts::UnblockTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "deletes the block row" do
    AccountBlock.create!(blocker_account: @alice, blocked_account: @bruno)
    Accounts::Unblock.new(blocker: @alice, blocked: @bruno).call

    assert_not AccountBlock.blocked_between?(@alice, @bruno)
  end
end