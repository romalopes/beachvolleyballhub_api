require "test_helper"

# ConversationsController (IDENTITY-291 Phase 1): participant-scoped inbox,
# idempotent creation, outsider 404s.
class Api::V1::ConversationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    # Fixture pair for read/mark_read (their conversation exists in fixtures).
    @alice = accounts(:one)
    @bruno = accounts(:two)
    @conversation = conversations(:alice_bruno)
    # An accepted friendship lets the fixture pair reach the messaging endpoints
    # (friend-only messaging policy, IDENTITY-291).
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)
    _, @alice_headers = sign_in_with_api_token(@alice.user)
    # Fresh pair for create tests: no conversation exists between them yet.
    @new_alice = create_account!(first_name: "Fresh Alice")
    @new_bruno = create_account!(first_name: "Fresh Bruno")
    # Create friendship for fresh accounts so they can message
    Friendship.create!(requester_account: @new_alice, recipient_account: @new_bruno, status: "accepted", responded_at: Time.current)
    _, @new_alice_headers = sign_in_with_api_token(@new_alice.user)
    _, @new_bruno_headers = sign_in_with_api_token(@new_bruno.user)
  end

  test "index lists only the caller's conversations with unread counts" do
    get "/api/v1/conversations", headers: @alice_headers

    assert_response :success
    rows = json_body["data"]
    assert_equal 1, rows.size
    assert_equal @conversation.id, rows.first["id"]
    assert_equal 1, rows.first["unread_count"], "Bruno's reply is newer than Alice's last read mark"
    assert_equal "Yes, Saturday 9am works.", rows.first["last_message"]["body"]
    assert_equal @bruno.id, rows.first["other_participant"]["id"]
  end

  test "index is empty for an account with no conversations" do
    outsider = create_account!(first_name: "Outsider")
    _, headers = sign_in_with_api_token(outsider.user)

    get "/api/v1/conversations", headers: headers

    assert_response :success
    assert_equal 0, json_body["data"].size
  end

  test "index requires authentication" do
    get "/api/v1/conversations", headers: json_headers

    assert_response :unauthorized
  end

  test "create starts a conversation with both participants" do
    assert_difference "Conversation.where.not(id: #{@conversation.id}).count", 1 do
      post "/api/v1/conversations",
           params: { recipient_account_id: @new_bruno.id }.to_json,
           headers: @new_alice_headers
    end

    assert_response :created
    conversation = Conversation.find(json_body["conversation"]["id"])
    assert conversation.includes_participant?(@new_alice)
    assert conversation.includes_participant?(@new_bruno)
  end

  test "create is idempotent for the same pair" do
    post "/api/v1/conversations", params: { recipient_account_id: @new_bruno.id }.to_json, headers: @new_alice_headers
    assert_response :created

    post "/api/v1/conversations", params: { recipient_account_id: @new_bruno.id }.to_json, headers: @new_alice_headers

    assert_response :success
    assert_equal json_body["conversation"]["id"],
                 Conversation.find_by(account_a_id: [ @new_alice.id, @new_bruno.id ].min,
                                      account_b_id: [ @new_alice.id, @new_bruno.id ].max).id,
                 "an existing pair resumes, never duplicates"
  end

  test "create refuses a blocked recipient" do
    AccountBlock.create!(blocker_account: @new_bruno, blocked_account: @new_alice)

    post "/api/v1/conversations", params: { recipient_account_id: @new_bruno.id }.to_json, headers: @new_alice_headers

    assert_response :unprocessable_entity
  end

  test "create refuses a missing recipient account" do
    post "/api/v1/conversations", params: { recipient_account_id: -1 }.to_json, headers: @new_alice_headers

    assert_response :not_found
  end

  test "show returns the conversation to a participant" do
    get "/api/v1/conversations/#{@conversation.id}", headers: @alice_headers

    assert_response :success
    assert_equal @conversation.id, json_body["conversation"]["id"]
    assert_equal 2, json_body["conversation"]["participants"].size
  end

  test "show hides another pair's conversation behind a 404" do
    outsider = create_account!(first_name: "Outsider")
    _, headers = sign_in_with_api_token(outsider.user)

    get "/api/v1/conversations/#{@conversation.id}", headers: headers

    assert_response :not_found
  end

  test "mark_read records the participant's read position" do
    patch "/api/v1/conversations/#{@conversation.id}/mark_read", headers: @alice_headers

    assert_response :success
    assert @conversation.participant_for(@alice).reload.last_read_at.present?

    get "/api/v1/conversations", headers: @alice_headers
    assert_equal 0, json_body["data"].first["unread_count"]
  end

  # GET /api/v1/conversations/by_slug/:slug (IDENTITY-291 slug deep-links)
  test "show_by_slug resolves the conversation by the other participant's account slug" do
    post "/api/v1/conversations", params: { recipient_account_id: @new_bruno.id }.to_json, headers: @new_alice_headers
    assert_response :created

    get "/api/v1/conversations/by_slug/#{@new_bruno.slug}", headers: @new_alice_headers

    assert_response :success
    assert_equal @new_bruno.id, json_body["conversation"]["other_participant"]["id"],
                 "the resolved conversation is the one with the account behind that slug"
  end

  test "show_by_slug 404s when the caller has no conversation with that account" do
    stranger = create_account!(first_name: "Stranger")

    get "/api/v1/conversations/by_slug/#{stranger.slug}", headers: @new_alice_headers

    assert_response :not_found, "a stranger's slug must not disclose any conversation"
  end

  test "show_by_slug 404s for an unknown slug" do
    get "/api/v1/conversations/by_slug/does-not-exist", headers: @new_alice_headers

    assert_response :not_found
  end
end

class Api::V1::ConversationsUnreadTotalTest < ActionDispatch::IntegrationTest
  setup do
    @alice = accounts(:one)
    _, @alice_headers = sign_in_with_api_token(@alice.user)
  end

  test "unread_total counts messages from the other side past the read mark" do
    get "/api/v1/conversations/unread_total", headers: @alice_headers

    assert_response :success
    assert_equal 1, json_body["unread_total"], "Bruno's fixture reply is unread for Alice"
  end

  test "unread_total is zero when everything is read" do
    conversations(:alice_bruno).mark_read_for!(@alice)

    get "/api/v1/conversations/unread_total", headers: @alice_headers

    assert_response :success
    assert_equal 0, json_body["unread_total"]
  end
end
