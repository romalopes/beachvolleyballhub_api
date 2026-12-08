require "test_helper"

class Api::V1::AccountBlocksControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
    @carol = accounts(:three)
    @alice_session = @alice.user.sessions.create!(api_token: SecureRandom.hex(32), api_token_expires_at: 1.day.from_now)
    @bruno_session = @bruno.user.sessions.create!(api_token: SecureRandom.hex(32), api_token_expires_at: 1.day.from_now)

    @alice_headers = { "Authorization" => "Bearer #{@alice_session.api_token}", "Accept" => "application/json", "Content-Type" => "application/json" }
    @bruno_headers = { "Authorization" => "Bearer #{@bruno_session.api_token}", "Accept" => "application/json", "Content-Type" => "application/json" }
  end

  test "create blocks an account" do
    post "/api/v1/account/blocks", params: { blocked_account_id: @bruno.id }.to_json, headers: @alice_headers
    assert_response :created
    assert AccountBlock.blocked_between?(@alice, @bruno)
  end

  test "create fails for self" do
    post "/api/v1/account/blocks", params: { blocked_account_id: @alice.id }.to_json, headers: @alice_headers
    assert_response :unprocessable_entity
  end

  test "create fails when already blocked" do
    AccountBlock.create!(blocker_account: @alice, blocked_account: @bruno)
    post "/api/v1/account/blocks", params: { blocked_account_id: @bruno.id }.to_json, headers: @alice_headers
    assert_response :unprocessable_entity
  end

  test "index lists blocked accounts" do
    AccountBlock.create!(blocker_account: @alice, blocked_account: @bruno)
    get "/api/v1/account/blocks", headers: @alice_headers
    assert_response :success
    assert_equal 1, json_body["data"].size
  end

  test "destroy unblocks an account" do
    AccountBlock.create!(blocker_account: @alice, blocked_account: @bruno)
    delete "/api/v1/account/blocks/#{@bruno.id}", headers: @alice_headers
    assert_response :no_content
    assert_not AccountBlock.blocked_between?(@alice, @bruno)
  end

  test "block cleans up existing friendship" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)
    post "/api/v1/account/blocks", params: { blocked_account_id: @bruno.id }.to_json, headers: @alice_headers
    assert_response :created

    friendship = Friendship.active_between(@alice, @bruno).first
    assert_nil friendship, "accepted friendship should be ended"
  end

  test "block cleans up pending requests" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    post "/api/v1/account/blocks", params: { blocked_account_id: @bruno.id }.to_json, headers: @alice_headers
    assert_response :created

    assert_not Friendship.active_between(@alice, @bruno).exists?
  end

  test "block removes follows in both directions" do
    AccountFollow.create!(follower_account: @alice, followed_account: @bruno)
    AccountFollow.create!(follower_account: @bruno, followed_account: @alice)
    post "/api/v1/account/blocks", params: { blocked_account_id: @bruno.id }.to_json, headers: @alice_headers
    assert_response :created

    assert_not @alice.following?(@bruno)
    assert_not @bruno.following?(@alice)
  end

  test "unblock does not restore relationships" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)
    AccountFollow.create!(follower_account: @alice, followed_account: @bruno)
    # Use the Block service to ensure cleanup runs
    Accounts::Block.new(blocker: @alice, blocked: @bruno).call

    delete "/api/v1/account/blocks/#{@bruno.id}", headers: @alice_headers
    assert_response :no_content

    assert_not @alice.friend_of?(@bruno)
    assert_not @alice.following?(@bruno)
    assert_not @bruno.following?(@alice)
  end
end