require "test_helper"

class Api::V1::FriendshipRequestsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
    @alice_session = @alice.user.sessions.create!(api_token: SecureRandom.hex(32), api_token_expires_at: 1.day.from_now)
    @bruno_session = @bruno.user.sessions.create!(api_token: SecureRandom.hex(32), api_token_expires_at: 1.day.from_now)

    @alice_headers = { "Authorization" => "Bearer #{@alice_session.api_token}", "Accept" => "application/json" }
    @bruno_headers = { "Authorization" => "Bearer #{@bruno_session.api_token}", "Accept" => "application/json" }
  end

  test "received lists pending requests for the current account" do
    Friendship.create!(requester_account: @bruno, recipient_account: @alice)
    get "/api/v1/friendship_requests/received", headers: @alice_headers
    assert_response :success
    assert_equal 1, json_body["data"].size
    assert_equal @bruno.id, json_body["data"][0]["requester"]["id"]
  end

  test "sent lists pending requests sent by the current account" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    get "/api/v1/friendship_requests/sent", headers: @alice_headers
    assert_response :success
    assert_equal 1, json_body["data"].size
    assert_equal @bruno.id, json_body["data"][0]["recipient"]["id"]
  end

  test "count returns the number of pending received friend requests" do
    Friendship.create!(requester_account: @bruno, recipient_account: @alice)
    Friendship.create!(requester_account: accounts(:three), recipient_account: @alice)
    get "/api/v1/friendship_requests/count", headers: @alice_headers
    assert_response :success
    assert_equal 2, json_body["count"]
  end

  test "count returns 0 when no pending requests" do
    get "/api/v1/friendship_requests/count", headers: @alice_headers
    assert_response :success
    assert_equal 0, json_body["count"]
  end
end