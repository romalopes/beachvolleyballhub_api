require "test_helper"

class AccountFollowTest < ActiveSupport::TestCase
  setup do
    @follower = accounts(:one)
    @followed = accounts(:two)
  end

  test "requires follower and followed accounts" do
    follow = AccountFollow.new
    assert_not follow.valid?
    assert_includes follow.errors[:follower_account], "must exist"
    assert_includes follow.errors[:followed_account], "must exist"
  end

  test "prevents self follow" do
    follow = AccountFollow.new(follower_account: @follower, followed_account: @follower)
    assert_not follow.valid?
    assert_includes follow.errors[:followed_account], "cannot be the same as the follower"
  end

  test "enforces one follow per ordered pair" do
    AccountFollow.create!(follower_account: @follower, followed_account: @followed)
    duplicate = AccountFollow.new(follower_account: @follower, followed_account: @followed)
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:follower_account_id], "has already been taken"
  end

  test "allows both directions independently (following is one-way)" do
    AccountFollow.create!(follower_account: @follower, followed_account: @followed)
    reciprocal = AccountFollow.new(follower_account: @followed, followed_account: @follower)
    assert reciprocal.valid?
  end

  test "is not silenced by default" do
    follow = AccountFollow.create!(follower_account: @follower, followed_account: @followed)
    assert_not follow.silenced?
  end

  test "silence! and unsilence! toggle silenced_at" do
    follow = AccountFollow.create!(follower_account: @follower, followed_account: @followed)
    follow.silence!
    assert follow.silenced?
    assert_not follow.reload.silenced_at.nil?

    follow.unsilence!
    assert_not follow.reload.silenced?
  end

  test "silenced and unsilenced scopes" do
    silenced = AccountFollow.create!(follower_account: @follower, followed_account: @followed, silenced_at: Time.current)
    unsilenced = AccountFollow.create!(follower_account: @followed, followed_account: @follower)

    assert_includes AccountFollow.silenced, silenced
    assert_includes AccountFollow.unsilenced, unsilenced
    assert_not_includes AccountFollow.silenced, unsilenced
  end

  test "database enforces the unique pair index" do
    AccountFollow.create!(follower_account: @follower, followed_account: @followed)
    assert_raises(ActiveRecord::RecordNotUnique) do
      AccountFollow.connection.execute(
        "INSERT INTO account_follows (follower_account_id, followed_account_id, created_at, updated_at) " \
        "VALUES (#{@follower.id}, #{@followed.id}, now(), now())"
      )
    end
  end

  test "database enforces the no-self-follow check constraint" do
    assert_raises(ActiveRecord::StatementInvalid) do
      AccountFollow.connection.execute(
        "INSERT INTO account_follows (follower_account_id, followed_account_id, created_at, updated_at) " \
        "VALUES (#{@follower.id}, #{@follower.id}, now(), now())"
      )
    end
  end
end
