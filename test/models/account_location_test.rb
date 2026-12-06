require "test_helper"

class AccountLocationTest < ActiveSupport::TestCase
  def verified_location!(name: "Test Location", account: nil)
    Location.create!(
      name: name,
      verification_status: "verified",
      verified_at: Time.current,
      source: "test",
      proposed_by_account: account
    )
  end

  def setup
    @account = accounts(:one)
    @other_account = accounts(:two)
    @location = verified_location!(name: "Bondi Beach")
  end

  test "requires role" do
    al = AccountLocation.new(account: @account, location: @location, visibility: "private")
    assert_not al.valid?
    assert_includes al.errors[:role], "is not included in the list"
  end

  test "role must be one of origin, base, current" do
    al = AccountLocation.new(account: @account, location: @location, role: "invalid", visibility: "private")
    assert_not al.valid?
    assert_includes al.errors[:role], "is not included in the list"
  end

  test "accepts valid roles" do
    AccountLocation::ROLES.each do |role|
      al = AccountLocation.new(account: @account, location: @location, role: role, visibility: "private")
      assert al.valid?, "Role #{role} should be valid"
    end
  end

  test "visibility defaults to private" do
    al = AccountLocation.new(account: @account, location: @location, role: "origin")
    assert_equal "private", al.visibility
    assert al.valid?
  end

  test "visibility can be set explicitly" do
    al = AccountLocation.new(account: @account, location: @location, role: "origin", visibility: "public")
    assert_equal "public", al.visibility
    assert al.valid?
  end

  test "visibility must be one of public, friends, private" do
    al = AccountLocation.new(account: @account, location: @location, role: "origin", visibility: "invalid")
    assert_not al.valid?
    assert_includes al.errors[:visibility], "is not included in the list"
  end

  test "requires account" do
    al = AccountLocation.new(location: @location, role: "origin", visibility: "private")
    assert_not al.valid?
    assert_includes al.errors[:account], "must exist"
  end

  test "requires location" do
    al = AccountLocation.new(account: @account, role: "origin", visibility: "private")
    assert_not al.valid?
    assert_includes al.errors[:location], "must exist"
  end

  test "only one active assignment per account and role" do
    AccountLocation.create!(account: @account, location: @location, role: "origin", visibility: "private")
    duplicate = AccountLocation.new(account: @account, location: @location, role: "origin", visibility: "public")
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:role], "has already been taken"
  end

  test "allows multiple active assignments with different roles" do
    AccountLocation.create!(account: @account, location: @location, role: "origin", visibility: "private")
    al = AccountLocation.new(account: @account, location: @location, role: "base", visibility: "private")
    assert al.valid?
  end

  test "allows replacing an ended assignment with same role" do
    existing = AccountLocation.create!(account: @account, location: @location, role: "origin", visibility: "private")
    existing.update!(ended_at: Time.current)
    al = AccountLocation.new(account: @account, location: @location, role: "origin", visibility: "public")
    assert al.valid?
  end

  test "validates location is usable by account" do
    # A pending proposal by another account is not usable
    proposal = Location.create!(name: "Pending Beach", proposed_by_account: @other_account)
    al = AccountLocation.new(account: @account, location: proposal, role: "origin", visibility: "private")
    assert_not al.valid?
    assert_includes al.errors[:location], "is not selectable by this account"
  end

  test "allows own pending proposal" do
    proposal = Location.create!(name: "My Proposal", proposed_by_account: @account)
    al = AccountLocation.new(account: @account, location: proposal, role: "origin", visibility: "private")
    assert al.valid?
  end

  test "active scope returns only non-ended assignments" do
    active = AccountLocation.create!(account: @account, location: @location, role: "origin", visibility: "private")
    ended = AccountLocation.create!(account: @account, location: @location, role: "base", visibility: "private", ended_at: Time.current)
    assert_includes AccountLocation.active, active
    assert_not_includes AccountLocation.active, ended
  end

  test "ended? and active? helpers" do
    active = AccountLocation.new(ended_at: nil)
    ended = AccountLocation.new(ended_at: Time.current)
    assert active.active?
    assert_not active.ended?
    assert ended.ended?
    assert_not ended.active?
  end

  test "database enforces unique active assignment per account and role" do
    AccountLocation.create!(account: @account, location: @location, role: "origin", visibility: "private")
    assert_raises(ActiveRecord::RecordNotUnique) do
      AccountLocation.connection.execute(
        "INSERT INTO account_locations (account_id, location_id, role, visibility, created_at, updated_at) VALUES (#{@account.id}, #{@location.id}, 'origin', 'public', now(), now())"
      )
    end
  end

  test "database enforces role check constraint" do
    assert_raises(ActiveRecord::StatementInvalid) do
      AccountLocation.connection.execute(
        "INSERT INTO account_locations (account_id, location_id, role, visibility, created_at, updated_at) VALUES (#{@account.id}, #{@location.id}, 'invalid_role', 'private', now(), now())"
      )
    end
  end

  test "database enforces visibility check constraint" do
    assert_raises(ActiveRecord::StatementInvalid) do
      AccountLocation.connection.execute(
        "INSERT INTO account_locations (account_id, location_id, role, visibility, created_at, updated_at) VALUES (#{@account.id}, #{@location.id}, 'origin', 'invalid_visibility', now(), now())"
      )
    end
  end
end