require "test_helper"

class AccountBlockTest < ActiveSupport::TestCase
  setup do
    @blocker = accounts(:one)
    @blocked = accounts(:two)
  end

  test "requires blocker and blocked accounts" do
    block = AccountBlock.new
    assert_not block.valid?
    assert_includes block.errors[:blocker_account], "must exist"
    assert_includes block.errors[:blocked_account], "must exist"
  end

  test "prevents self blocking" do
    block = AccountBlock.new(blocker_account: @blocker, blocked_account: @blocker)
    assert_not block.valid?
    assert_includes block.errors[:blocked_account], "cannot be the same as the blocker"
  end

  test "enforces one directional block per pair" do
    AccountBlock.create!(blocker_account: @blocker, blocked_account: @blocked)
    duplicate = AccountBlock.new(blocker_account: @blocker, blocked_account: @blocked)
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:blocker_account_id], "has already been taken"
  end

  test "allows blocks in both directions independently (directional storage)" do
    AccountBlock.create!(blocker_account: @blocker, blocked_account: @blocked)
    reciprocal = AccountBlock.new(blocker_account: @blocked, blocked_account: @blocker)
    assert reciprocal.valid?
  end

  test "blocked_between? treats the pair as mutually blocked" do
    assert_not AccountBlock.blocked_between?(@blocker, @blocked)

    AccountBlock.create!(blocker_account: @blocker, blocked_account: @blocked)
    assert AccountBlock.blocked_between?(@blocker, @blocked)
    # Mutual effect: asking from the blocked account's side also reports blocked.
    assert AccountBlock.blocked_between?(@blocked, @blocker)
  end

  test "blocked_between? is safe with nil and the same account" do
    assert_not AccountBlock.blocked_between?(@blocker, nil)
    assert_not AccountBlock.blocked_between?(nil, @blocked)
    assert_not AccountBlock.blocked_between?(@blocker, @blocker)
  end

  test "database enforces the unique directional pair" do
    AccountBlock.create!(blocker_account: @blocker, blocked_account: @blocked)
    assert_raises(ActiveRecord::RecordNotUnique) do
      AccountBlock.connection.execute(
        "INSERT INTO account_blocks (blocker_account_id, blocked_account_id, created_at, updated_at) " \
        "VALUES (#{@blocker.id}, #{@blocked.id}, now(), now())"
      )
    end
  end

  test "database enforces the no-self-block check constraint" do
    assert_raises(ActiveRecord::StatementInvalid) do
      AccountBlock.connection.execute(
        "INSERT INTO account_blocks (blocker_account_id, blocked_account_id, created_at, updated_at) " \
        "VALUES (#{@blocker.id}, #{@blocker.id}, now(), now())"
      )
    end
  end
end
