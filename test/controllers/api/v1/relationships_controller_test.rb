require "test_helper"

class Api::V1::RelationshipsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
    @alice_session = @alice.user.sessions.create!(api_token: SecureRandom.hex(32), api_token_expires_at: 1.day.from_now)
    @bruno_session = @bruno.user.sessions.create!(api_token: SecureRandom.hex(32), api_token_expires_at: 1.day.from_now)

    @alice_headers = { "Authorization" => "Bearer #{@alice_session.api_token}", "Accept" => "application/json" }
    @bruno_headers = { "Authorization" => "Bearer #{@bruno_session.api_token}", "Accept" => "application/json" }
  end

  test "show returns relationship state for two accounts with no connection" do
    get "/api/v1/accounts/#{@bruno.id}/relationship", headers: @alice_headers
    assert_response :success

    rel = json_body["relationship"]
    assert_equal false, rel["is_following"]
    assert_equal false, rel["is_followed_by"]
    assert_equal false, rel["is_friend"]
    assert_nil rel["friendship_status"]
    assert_nil rel["pending_friendship"]
    assert_equal false, rel["is_blocked"]
    assert_equal false, rel["has_blocked_viewer"]
    assert_equal true, rel["can_send_friend_request"]
    assert_nil rel["friendship_cooldown_until"]
  end

  test "show returns correct state when following" do
    AccountFollow.create!(follower_account: @alice, followed_account: @bruno)
    get "/api/v1/accounts/#{@bruno.id}/relationship", headers: @alice_headers
    assert_response :success

    rel = json_body["relationship"]
    assert_equal true, rel["is_following"]
    assert_equal false, rel["is_followed_by"]
  end

  test "show returns correct state when followed by" do
    AccountFollow.create!(follower_account: @bruno, followed_account: @alice)
    get "/api/v1/accounts/#{@bruno.id}/relationship", headers: @alice_headers
    assert_response :success

    rel = json_body["relationship"]
    assert_equal false, rel["is_following"]
    assert_equal true, rel["is_followed_by"]
  end

  test "show returns correct state when friends" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)
    get "/api/v1/accounts/#{@bruno.id}/relationship", headers: @alice_headers
    assert_response :success

    rel = json_body["relationship"]
    assert_equal true, rel["is_friend"]
    assert_equal "accepted", rel["friendship_status"]
  end

  test "show returns pending friendship with direction" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    get "/api/v1/accounts/#{@bruno.id}/relationship", headers: @alice_headers
    assert_response :success

    rel = json_body["relationship"]
    assert_equal "pending", rel["friendship_status"]
    assert_equal "sent", rel["pending_friendship"]["direction"]

    # From recipient's perspective
    get "/api/v1/accounts/#{@alice.id}/relationship", headers: @bruno_headers
    assert_response :success
    rel = json_body["relationship"]
    assert_equal "received", rel["pending_friendship"]["direction"]
  end

  test "show returns blocked state" do
    AccountBlock.create!(blocker_account: @alice, blocked_account: @bruno)
    get "/api/v1/accounts/#{@bruno.id}/relationship", headers: @alice_headers
    assert_response :success

    rel = json_body["relationship"]
    assert_equal true, rel["is_blocked"]
    assert_equal false, rel["has_blocked_viewer"]
    assert_equal false, rel["can_send_friend_request"]
  end

  test "show returns has_blocked_viewer when other blocked current" do
    AccountBlock.create!(blocker_account: @bruno, blocked_account: @alice)
    get "/api/v1/accounts/#{@bruno.id}/relationship", headers: @alice_headers
    assert_response :success

    rel = json_body["relationship"]
    assert_equal false, rel["is_blocked"]
    assert_equal true, rel["has_blocked_viewer"]
    assert_equal false, rel["can_send_friend_request"]
  end

  test "show returns cooldown until when decline is recent" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "declined", responded_at: 5.days.ago)
    get "/api/v1/accounts/#{@bruno.id}/relationship", headers: @alice_headers
    assert_response :success

    rel = json_body["relationship"]
    assert_not_nil rel["friendship_cooldown_until"]
    assert_equal false, rel["can_send_friend_request"]
  end

  test "show returns no cooldown when cooldown expired" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "declined", responded_at: 35.days.ago)
    get "/api/v1/accounts/#{@bruno.id}/relationship", headers: @alice_headers
    assert_response :success

    rel = json_body["relationship"]
    assert_nil rel["friendship_cooldown_until"]
    assert_equal true, rel["can_send_friend_request"]
  end

  test "show uses private no-store cache headers" do
    get "/api/v1/accounts/#{@bruno.id}/relationship", headers: @alice_headers
    assert_response :success
    assert_equal "private, no-store", response.headers["Cache-Control"]
  end
end