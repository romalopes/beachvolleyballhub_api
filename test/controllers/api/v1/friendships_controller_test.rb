require "test_helper"

class Api::V1::FriendshipsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
    @alice_user = @alice.user
    @bruno_user = @bruno.user

    @alice_session = @alice_user.sessions.create!(api_token: SecureRandom.hex(32), api_token_expires_at: 1.day.from_now)
    @bruno_session = @bruno_user.sessions.create!(api_token: SecureRandom.hex(32), api_token_expires_at: 1.day.from_now)

    @alice_headers = { "Authorization" => "Bearer #{@alice_session.api_token}", "Accept" => "application/json", "Content-Type" => "application/json" }
    @bruno_headers = { "Authorization" => "Bearer #{@bruno_session.api_token}", "Accept" => "application/json", "Content-Type" => "application/json" }
  end

  test "create sends a friend request" do
    post "/api/v1/friendships", params: { recipient_account_id: @bruno.id }.to_json, headers: @alice_headers
    assert_response :created
    assert_equal "pending", json_body["friendship"]["status"]
  end
end