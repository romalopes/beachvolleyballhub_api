require "test_helper"

class Api::V1::AccountFollowsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
    @alice_session = @alice.user.sessions.create!(api_token: SecureRandom.hex(32), api_token_expires_at: 1.day.from_now)
    @bruno_session = @bruno.user.sessions.create!(api_token: SecureRandom.hex(32), api_token_expires_at: 1.day.from_now)

    @alice_headers = { "Authorization" => "Bearer #{@alice_session.api_token}", "Accept" => "application/json", "Content-Type" => "application/json" }
    @bruno_headers = { "Authorization" => "Bearer #{@bruno_session.api_token}", "Accept" => "application/json", "Content-Type" => "application/json" }
  end

  test "create follows an account" do
    post "/api/v1/account/follows", params: { followed_account_id: @bruno.id }.to_json, headers: @alice_headers
    assert_response :created
    assert_equal @bruno.id, json_body["follow"]["followed"]["id"]
    assert_nil json_body["follow"]["silenced_at"]
  end

  test "create fails for self" do
    post "/api/v1/account/follows", params: { followed_account_id: @alice.id }.to_json, headers: @alice_headers
    assert_response :unprocessable_entity
  end

  test "create fails when blocked" do
    AccountBlock.create!(blocker_account: @bruno, blocked_account: @alice)
    post "/api/v1/account/follows", params: { followed_account_id: @bruno.id }.to_json, headers: @alice_headers
    assert_response :unprocessable_entity
  end

  test "destroy unfollows an account" do
    AccountFollow.create!(follower_account: @alice, followed_account: @bruno)
    delete "/api/v1/account/follows/#{@bruno.id}", headers: @alice_headers
    assert_response :no_content
    assert_not @alice.following?(@bruno)
  end

  test "followers lists accounts following the current account" do
    AccountFollow.create!(follower_account: @bruno, followed_account: @alice)
    get "/api/v1/account/follows/followers", headers: @alice_headers
    assert_response :success
    assert_equal 1, json_body["data"].size
  end

  test "following lists accounts followed by the current account" do
    AccountFollow.create!(follower_account: @alice, followed_account: @bruno)
    get "/api/v1/account/follows/following", headers: @alice_headers
    assert_response :success
    assert_equal 1, json_body["data"].size
  end

  test "silence silences a follower" do
    follow = AccountFollow.create!(follower_account: @bruno, followed_account: @alice)
    post "/api/v1/account/follows/#{@bruno.id}/silence", headers: @alice_headers
    assert_response :success
    assert_not_nil json_body["follow"]["silenced_at"]
  end

  test "unsilence unsilences a follower" do
    follow = AccountFollow.create!(follower_account: @bruno, followed_account: @alice, silenced_at: Time.current)
    post "/api/v1/account/follows/#{@bruno.id}/unsilence", headers: @alice_headers
    assert_response :success
    assert_nil json_body["follow"]["silenced_at"]
  end
end