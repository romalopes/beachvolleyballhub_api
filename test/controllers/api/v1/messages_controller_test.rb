require "test_helper"

# MessagesController (IDENTITY-291 Phase 1): sender-only edit and soft delete.
class Api::V1::MessagesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
    @message = messages(:hello_from_alice) # Alice's message to Bruno
    _, @alice_headers = sign_in_with_api_token(@alice.user)
    _, @bruno_headers = sign_in_with_api_token(@bruno.user)
    @outsider = create_account!(first_name: "Outsider")
    _, @outsider_headers = sign_in_with_api_token(@outsider.user)
  end

  test "the sender edits their own message and edited_at is stamped" do
    patch "/api/v1/messages/#{@message.id}", params: { body: "See you Saturday!" }.to_json, headers: @alice_headers

    assert_response :success
    payload = json_body["message"]
    assert_equal "See you Saturday!", payload["body"]
    assert payload["edited"]
    assert payload["edited_at"].present?
  end

  test "the recipient cannot edit somebody else's message" do
    patch "/api/v1/messages/#{@message.id}", params: { body: "hijacked" }.to_json, headers: @bruno_headers

    assert_response :forbidden
    assert_equal "Hello Bruno, see you at training?", @message.reload.body
  end

  test "an outsider gets a 404, not a 403, for a message they cannot see" do
    patch "/api/v1/messages/#{@message.id}", params: { body: "sneak" }.to_json, headers: @outsider_headers

    assert_response :not_found
  end

  test "the sender soft-deletes their own message and a tombstone remains" do
    delete "/api/v1/messages/#{@message.id}", headers: @alice_headers

    assert_response :success
    assert json_body["message"]["deleted"]
    assert_nil json_body["message"]["body"]

    @message.reload
    assert @message.deleted?
    assert Message.exists?(@message.id), "soft delete keeps the row"
  end

  test "the recipient cannot delete somebody else's message" do
    delete "/api/v1/messages/#{@message.id}", headers: @bruno_headers

    assert_response :forbidden
    assert_not @message.reload.deleted?
  end
end
