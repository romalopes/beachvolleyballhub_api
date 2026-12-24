require "test_helper"

# GroupAnnouncementsController (IDENTITY-291 Phase 3): owner-only publishing,
# member-scoped reading, auditable edits.
class Api::V1::GroupAnnouncementsControllerTest < ActionDispatch::IntegrationTest
  setup do
    # u19_squad: accounts(:two) is the active owner, accounts(:one) a member.
    @group = groups(:u19_squad)
    @owner = accounts(:two)
    @member = accounts(:one)
    @announcement = group_announcements(:u19_training_change)
    _, @owner_headers = sign_in_with_api_token(@owner.user)
    _, @member_headers = sign_in_with_api_token(@member.user)
    @outsider = create_account!(first_name: "Outsider")
    _, @outsider_headers = sign_in_with_api_token(@outsider.user)
  end

  test "a member lists the group's announcement history newest first" do
    newest = @group.group_announcements.create!(author: @owner, body: "Second post")

    get "/api/v1/groups/#{@group.id}/announcements", headers: @member_headers

    assert_response :success
    assert_equal [ newest.id, @announcement.id ], json_body["data"].map { |a| a["id"] }
  end

  test "a non-member cannot read the announcements" do
    get "/api/v1/groups/#{@group.id}/announcements", headers: @outsider_headers

    assert_response :forbidden
  end

  test "the owner publishes an announcement" do
    assert_enqueued_with(job: GroupAnnouncementFanoutJob) do
      post "/api/v1/groups/#{@group.id}/announcements",
           params: { body: "Court 3 booked for us" }.to_json,
           headers: @owner_headers
    end

    assert_response :created
    announcement = GroupAnnouncement.find(json_body["announcement"]["id"])
    assert_equal "Court 3 booked for us", announcement.body
    assert_equal @owner.id, announcement.author_id
  end

  test "a member cannot publish, even by calling the API directly" do
    post "/api/v1/groups/#{@group.id}/announcements",
         params: { body: "not my group" }.to_json,
         headers: @member_headers

    assert_response :forbidden
    assert_equal 1, GroupAnnouncement.where(group_id: @group.id).count
  end

  test "an outsider cannot publish" do
    post "/api/v1/groups/#{@group.id}/announcements",
         params: { body: "spam" }.to_json,
         headers: @outsider_headers

    assert_response :forbidden
  end

  test "the author edits an announcement and edited_at is stamped" do
    patch "/api/v1/group_announcements/#{@announcement.id}",
          params: { body: "Training moved to Sunday" }.to_json,
          headers: @owner_headers

    assert_response :success
    payload = json_body["announcement"]
    assert_equal "Training moved to Sunday", payload["body"]
    assert payload["edited"]
  end

  test "a non-author member cannot edit an announcement" do
    patch "/api/v1/group_announcements/#{@announcement.id}",
          params: { body: "rewritten" }.to_json,
          headers: @member_headers

    assert_response :forbidden
  end

  test "an outsider gets a 404 for an announcement in a group they cannot read" do
    patch "/api/v1/group_announcements/#{@announcement.id}",
          params: { body: "sneak" }.to_json,
          headers: @outsider_headers

    assert_response :not_found
  end

  test "the author soft-deletes an announcement and it leaves the visible list" do
    delete "/api/v1/group_announcements/#{@announcement.id}", headers: @owner_headers

    assert_response :success
    assert json_body["announcement"]["deleted"]

    get "/api/v1/groups/#{@group.id}/announcements", headers: @member_headers
    assert_equal 0, json_body["data"].size
  end
end
