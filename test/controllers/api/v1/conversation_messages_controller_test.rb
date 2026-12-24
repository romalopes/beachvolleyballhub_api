require "test_helper"

# ConversationMessagesController (IDENTITY-291 Phase 1): participant-only send
# and read, pagination, notification fan-out on send.
class Api::V1::ConversationMessagesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
    @conversation = conversations(:alice_bruno)
    # An accepted friendship lets the fixture pair reach the messaging endpoints
    # (friend-only messaging policy, IDENTITY-291).
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)
    _, @alice_headers = sign_in_with_api_token(@alice.user)
    _, @bruno_headers = sign_in_with_api_token(@bruno.user)
    @outsider = create_account!(first_name: "Outsider")
    _, @outsider_headers = sign_in_with_api_token(@outsider.user)
  end

  test "a participant lists the conversation's messages newest first" do
    get "/api/v1/conversations/#{@conversation.id}/messages", headers: @alice_headers

    assert_response :success
    bodies = json_body["data"].map { |m| m["body"] }
    assert_equal [ "Yes, Saturday 9am works.", "Hello Bruno, see you at training?" ], bodies
    assert json_body["meta"].present?
  end

  test "a non-participant cannot read the messages (404, no disclosure)" do
    get "/api/v1/conversations/#{@conversation.id}/messages", headers: @outsider_headers

    assert_response :not_found
  end

  test "a participant sends a message and the other side is notified once" do
    assert_difference "Notification.count", 1 do
      post "/api/v1/conversations/#{@conversation.id}/messages",
           params: { body: "Great, see you there" }.to_json,
           headers: @alice_headers
    end

    assert_response :created
    message = Message.find(json_body["message"]["id"])
    assert_equal "Great, see you there", message.body
    assert_equal @alice.id, message.sender_id
    assert_equal @bruno.id, Notification.last.account_id
  end

  test "the sender id cannot be spoofed through the request body" do
    post "/api/v1/conversations/#{@conversation.id}/messages",
         params: { body: "forged", sender_id: @bruno.id }.to_json,
         headers: @alice_headers

    assert_response :created
    assert_equal @alice.id, Message.find(json_body["message"]["id"]).sender_id
  end

  test "a non-participant cannot send into the conversation" do
    post "/api/v1/conversations/#{@conversation.id}/messages",
         params: { body: "sneak" }.to_json,
         headers: @outsider_headers

    assert_response :not_found
  end

  test "an empty body is rejected" do
    post "/api/v1/conversations/#{@conversation.id}/messages",
         params: { body: "   " }.to_json,
         headers: @alice_headers

    assert_response :unprocessable_entity
  end

  test "a blocked pair cannot exchange further messages" do
    AccountBlock.create!(blocker_account: @bruno, blocked_account: @alice)

    post "/api/v1/conversations/#{@conversation.id}/messages",
         params: { body: "still here?" }.to_json,
         headers: @alice_headers

    assert_response :unprocessable_entity
  end
end
