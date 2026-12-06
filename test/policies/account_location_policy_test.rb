require "test_helper"

class AccountLocationPolicyTest < ActiveSupport::TestCase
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
    @user = @account.user
    @other_user = @other_account.user

    @location = verified_location!(name: "Bondi Beach")

    @own_private = AccountLocation.create!(account: @account, location: @location, role: "origin", visibility: "private")
    @own_public = AccountLocation.create!(account: @account, location: @location, role: "base", visibility: "public")
    @own_friends = AccountLocation.create!(account: @account, location: @location, role: "current", visibility: "friends")

    @other_private = AccountLocation.create!(account: @other_account, location: @location, role: "origin", visibility: "private")
    @other_public = AccountLocation.create!(account: @other_account, location: @location, role: "base", visibility: "public")
  end

  # Owner access
  test "owner can see own private assignment" do
    policy = AccountLocationPolicy.new(@user, @own_private)
    assert policy.show?
    assert policy.update?
    assert policy.destroy?
  end

  test "owner can see own public assignment" do
    policy = AccountLocationPolicy.new(@user, @own_public)
    assert policy.show?
  end

  test "owner can see own friends assignment" do
    policy = AccountLocationPolicy.new(@user, @own_friends)
    assert policy.show?
  end

  test "owner can create assignments" do
    policy = AccountLocationPolicy.new(@user, AccountLocation.new)
    assert policy.create?
  end

  test "owner can list own assignments" do
    policy = AccountLocationPolicy.new(@user, AccountLocation)
    assert policy.index?
  end

  # Other user access
  test "other user cannot see private assignment" do
    policy = AccountLocationPolicy.new(@other_user, @own_private)
    assert_not policy.show?
    assert_not policy.update?
    assert_not policy.destroy?
  end

  test "other user cannot see friends assignment" do
    policy = AccountLocationPolicy.new(@other_user, @own_friends)
    assert_not policy.show?
  end

  test "other user cannot see public assignment via policy (public access via scope)" do
    # The policy denies direct access, but public scope allows it
    policy = AccountLocationPolicy.new(@other_user, @own_public)
    assert_not policy.show?
  end

  test "other user can create assignments for their own account" do
    policy = AccountLocationPolicy.new(@other_user, AccountLocation.new)
    assert policy.create?
  end

  # Admin/Curator access
  test "admin cannot bypass private visibility" do
    admin_user = users(:two) # users(:two) has admin role
    admin_user.add_role(:admin) unless admin_user.admin?
    policy = AccountLocationPolicy.new(admin_user, @own_private)
    assert_not policy.show?
    assert_not policy.update?
    assert_not policy.destroy?
  end

  test "curator cannot bypass private visibility" do
    curator_user = users(:three)
    curator_user.add_role(:curator) unless curator_user.curator?
    policy = AccountLocationPolicy.new(curator_user, @own_private)
    assert_not policy.show?
  end

  # Scope tests
  test "scope returns all owner's assignments" do
    scope = Pundit.policy_scope!(@user, AccountLocation)
    assert_includes scope, @own_private
    assert_includes scope, @own_public
    assert_includes scope, @own_friends
    assert_not_includes scope, @other_private
    assert_not_includes scope, @other_public
  end

  test "scope returns nothing for user without account" do
    user_without_account = User.create!(email_address: "noaccount@example.com", password: "password123", email_verified_at: Time.current)
    scope = Pundit.policy_scope!(user_without_account, AccountLocation)
    assert_empty scope
  end

  test "publicly_visible scope only returns public active assignments" do
    public_assignments = AccountLocation.publicly_visible
    assert_includes public_assignments, @own_public
    assert_includes public_assignments, @other_public
    assert_not_includes public_assignments, @own_private
    assert_not_includes public_assignments, @own_friends
    assert_not_includes public_assignments, @other_private
  end
end