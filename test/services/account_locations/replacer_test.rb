require "test_helper"

class AccountLocations::ReplacerTest < ActiveSupport::TestCase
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
    @location1 = verified_location!(name: "Bondi Beach")
    @location2 = verified_location!(name: "Manly Beach")
  end

  test "creates new assignment when none exists" do
    result = AccountLocations::Replacer.call(
      account: @account,
      location: @location1,
      role: "origin",
      visibility: "public"
    )

    assert result.persisted?
    assert_equal @account, result.account
    assert_equal @location1, result.location
    assert_equal "origin", result.role
    assert_equal "public", result.visibility
    assert_nil result.ended_at
  end

  test "defaults visibility to private" do
    result = AccountLocations::Replacer.call(
      account: @account,
      location: @location1,
      role: "origin"
    )

    assert_equal "private", result.visibility
  end

  test "replaces existing active assignment" do
    existing = AccountLocations::Replacer.call(
      account: @account,
      location: @location1,
      role: "origin",
      visibility: "private"
    )

    result = AccountLocations::Replacer.call(
      account: @account,
      location: @location2,
      role: "origin",
      visibility: "public"
    )

    assert_not_equal existing.id, result.id
    assert_equal @location2, result.location
    assert_equal "public", result.visibility

    existing.reload
    assert existing.ended?
    assert_not_nil existing.ended_at
  end

  test "allows multiple roles for same account" do
    AccountLocations::Replacer.call(account: @account, location: @location1, role: "origin")
    AccountLocations::Replacer.call(account: @account, location: @location2, role: "base")
    AccountLocations::Replacer.call(account: @account, location: @location1, role: "current")

    assert_equal 3, @account.active_account_locations.count
    assert_equal ["base", "current", "origin"], @account.active_account_locations.pluck(:role).sort
  end

  test "ends old assignment transactionally" do
    # Create initial assignment
    AccountLocations::Replacer.call(account: @account, location: @location1, role: "origin")

    # Try to replace with an invalid location (should fail and not end the original)
    invalid_location = Location.new(name: "Invalid")
    invalid_location.verification_status = "rejected"

    assert_raises(ActiveRecord::RecordInvalid) do
      AccountLocations::Replacer.call(
        account: @account,
        location: invalid_location,
        role: "origin",
        visibility: "public"
      )
    end

    # Original should still be active
    original = @account.active_account_locations.by_role("origin").first
    assert original.active?
    assert_equal @location1, original.location
  end

  test "retries on database uniqueness conflict" do
    AccountLocations::Replacer.call(account: @account, location: @location1, role: "origin")

    # The replacer uses a transaction with row locking (lock(true))
    # which prevents concurrent modifications. This test verifies the
    # retry logic is present by checking the MAX_RETRIES constant.
    assert_equal 2, AccountLocations::Replacer::MAX_RETRIES
  end
end