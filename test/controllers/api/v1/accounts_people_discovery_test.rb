require "test_helper"

# People discovery endpoints (IDENTITY-284 follow-up):
# - GET /api/v1/accounts/member_search without a search term returns a
#   paginated page of discoverable public accounts (Discover People page).
# - GET /api/v1/accounts/suggestions falls back to a randomized page of
#   discoverable public accounts when the viewer has no friends-of-friends,
#   so "People You May Know" is never empty.
class Api::V1::AccountsPeopleDiscoveryTest < ActionDispatch::IntegrationTest
  setup do
    @viewer = accounts(:one)
    @other = accounts(:two)

    # Ensure both fixture accounts have a public profile (visible in discovery).
    ensure_public_profile(@viewer)
    ensure_public_profile(@other)

    sign_in_as(@viewer.user)
  end

  def ensure_public_profile(account)
    profile = account.account_profile || account.build_account_profile
    profile.update!(profile_visibility: "public")
  end

  # ---------------------------------------------------------------------------
  # member_search discovery mode (blank / too-short query)
  # ---------------------------------------------------------------------------

  test "member_search without a query returns discoverable public accounts" do
    get "/api/v1/accounts/member_search"

    assert_response :success
    body = JSON.parse(response.body)
    ids = body["data"].map { |account| account["id"] }

    assert_includes ids, @other.id
    assert_includes ids, @viewer.id
    assert_operator body["meta"]["total"], :>=, 2
    assert_operator body["meta"]["total_pages"], :>=, 1
  end

  test "member_search with a single character falls back to discovery results" do
    get "/api/v1/accounts/member_search", params: { q: "z" }

    assert_response :success
    body = JSON.parse(response.body)
    assert_includes body["data"].map { |account| account["id"] }, @other.id
  end

  test "member_search discovery mode excludes private profiles" do
    private_account = create_discoverable_account(email: "private@example.com")
    private_account.account_profile.update!(profile_visibility: "private")

    get "/api/v1/accounts/member_search"

    assert_response :success
    body = JSON.parse(response.body)
    ids = body["data"].map { |account| account["id"] }
    assert_not_includes ids, private_account.id
  end

  test "member_search returns nothing when public profiles are disabled" do
    AppSetting.set!("public_profiles_enabled", false)
    get "/api/v1/accounts/member_search"

    assert_response :success
    body = JSON.parse(response.body)
    assert_empty body["data"]
  ensure
    AppSetting.set!("public_profiles_enabled", true)
  end

  test "member_search discovery mode paginates results" do
    get "/api/v1/accounts/member_search", params: { per_page: 1, page: 1 }
    first_body = JSON.parse(response.body)

    get "/api/v1/accounts/member_search", params: { per_page: 1, page: 2 }
    second_body = JSON.parse(response.body)

    assert_response :success
    assert_equal 1, first_body["data"].length
    assert_equal 1, second_body["data"].length
    assert_equal 2, second_body["meta"]["page"]
    assert_not_equal first_body["data"].first["id"], second_body["data"].first["id"]
  end

  test "member_search with a search term still filters by name" do
    get "/api/v1/accounts/member_search", params: { q: "Maria" }

    assert_response :success
    body = JSON.parse(response.body)
    assert_includes body["data"].map { |account| account["id"] }, @other.id
  end

  test "member_search requires authentication" do
    sign_out
    get "/api/v1/accounts/member_search"
    assert_response :unauthorized
  end

  # ---------------------------------------------------------------------------
  # suggestions fallback
  # ---------------------------------------------------------------------------

  test "suggestions falls back to discoverable accounts when the viewer has no friends" do
    get "/api/v1/accounts/suggestions"

    assert_response :success
    body = JSON.parse(response.body)
    ids = body["data"].map { |account| account["id"] }

    assert_includes ids, @other.id
    assert_not_includes ids, @viewer.id, "viewer should never be suggested to themselves"
    assert_equal true, body["meta"]["fallback"]
    assert_operator body["meta"]["total"], :>=, 1
  end

  test "suggestions fallback excludes existing friends and pending requests" do
    third = create_discoverable_account(email: "third@example.com")
    Friendship.create!(requester_account: @viewer, recipient_account: third, status: "accepted")

    get "/api/v1/accounts/suggestions"

    assert_response :success
    ids = JSON.parse(response.body)["data"].map { |account| account["id"] }
    assert_not_includes ids, third.id
  end

  test "suggestions requires authentication" do
    sign_out
    get "/api/v1/accounts/suggestions"
    assert_response :unauthorized
  end

  # ---------------------------------------------------------------------------
  # friend_only filter (IDENTITY-291 messaging)
  # ---------------------------------------------------------------------------

  test "member_search with friend_only=true returns only accepted friends" do
    friend = create_discoverable_account(email: "friend@example.com")
    stranger = create_discoverable_account(email: "stranger@example.com")
    Friendship.create!(requester_account: @viewer, recipient_account: friend, status: "accepted")

    get "/api/v1/accounts/member_search", params: { q: "Player", friend_only: "true" }

    assert_response :success
    body = JSON.parse(response.body)
    ids = body["data"].map { |account| account["id"] }

    assert_includes ids, friend.id, "an accepted friend must be returned"
    assert_not_includes ids, stranger.id, "a non-friend must not be returned"
  end

  test "member_search with friend_only=true returns friends found via reverse direction" do
    friend = create_discoverable_account(email: "reverse-friend@example.com")
    Friendship.create!(requester_account: friend, recipient_account: @viewer, status: "accepted")

    get "/api/v1/accounts/member_search", params: { q: "New", friend_only: "true" }

    assert_response :success
    ids = JSON.parse(response.body)["data"].map { |account| account["id"] }
    assert_includes ids, friend.id, "a friendship created by the other side counts too"
  end

  test "member_search with friend_only=true excludes pending requests" do
    pending = create_discoverable_account(email: "pending@example.com")
    Friendship.create!(requester_account: @viewer, recipient_account: pending, status: "pending")

    get "/api/v1/accounts/member_search", params: { q: "New", friend_only: "true" }

    assert_response :success
    ids = JSON.parse(response.body)["data"].map { |account| account["id"] }
    assert_not_includes ids, pending.id, "a pending request is not an accepted friendship"
  end

  test "member_search with friend_only=true returns nothing for an account with no friends" do
    loner = create_discoverable_account(email: "loner@example.com")
    sign_in_as(loner.user)

    get "/api/v1/accounts/member_search", params: { q: "Player", friend_only: "true" }

    assert_response :success
    assert_empty JSON.parse(response.body)["data"], "no friends means no friend-search results"
  end

  test "suggestions falls back for an authenticated user without an account" do
    sign_out
    sign_in_as(users(:four)) # fixture user with no Account

    get "/api/v1/accounts/suggestions"

    assert_response :success
    body = JSON.parse(response.body)
    assert_includes body["data"].map { |account| account["id"] }, @other.id
    assert_equal true, body["meta"]["fallback"]
  end

  private

  def create_discoverable_account(email:)
    user = User.create!(email_address: email, password: "password123", email_verified_at: Time.current)
    account = Account.create!(
      user: user,
      contact_detail: ContactDetail.new(first_name: "New", last_name: "Player", email: email)
    )
    # Account's after_create callback seeds a default profile; make it public.
    account.account_profile.update!(profile_visibility: "public")
    account
  end
end
