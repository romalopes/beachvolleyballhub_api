require "test_helper"

class Api::V1::PublicProfilesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @account = accounts(:one)
    @account.update!(slug: "public-profile-test")
    @player = player_profiles(:john_player)
    @profile = @account.create_account_profile!(profile_visibility: "public", bio: "Public bio")
    _session, @owner_headers = sign_in_with_api_token(@account.user)
    _session, @stranger_headers = sign_in_with_api_token(accounts(:two).user)
  end

  test "anonymous visitor can read a public profile without private keys" do
    get "/api/v1/profiles/#{@account.slug}", headers: json_headers
    assert_response :success
    assert_equal "profile", json_body["tabs"].first["key"]
    assert_equal @account.slug, json_body["profile"]["slug"]
    assert_equal "Public bio", json_body["profile"]["bio"]
    assert_not json_body["profile"].key?("section_visibility")
    assert_not json_body["profile"].key?("email")
    assert_not json_body["profile"].key?("phone")
    assert_not json_body["profile"].key?("date_of_birth")
    assert_equal false, json_body["viewer"]["can_edit"]
    assert_match "public", response.headers["Cache-Control"]
  end

  test "private profile looks missing to anonymous and unrelated users" do
    @profile.update!(profile_visibility: "private")
    get "/api/v1/profiles/#{@account.slug}", headers: json_headers
    assert_response :not_found

    get "/api/v1/profiles/#{@account.slug}", headers: @stranger_headers
    assert_response :not_found

    get "/api/v1/profiles/#{@account.slug}", headers: @owner_headers
    assert_response :success
    assert_equal true, json_body["viewer"]["can_edit"]
    assert_includes response.headers["Cache-Control"], "private"
  end

  test "hidden role section returns 404 and is omitted from tabs" do
    @profile.update!(section_visibility: { "player" => "private" })
    get "/api/v1/profiles/#{@account.slug}", headers: json_headers
    assert_response :success
    assert_not json_body["tabs"].any? { |tab| tab["key"] == "player" }

    get "/api/v1/profiles/#{@account.slug}/player", headers: json_headers
    assert_response :not_found

    get "/api/v1/profiles/#{@account.slug}/player", headers: @owner_headers
    assert_response :success
  end

  test "owner show update and preview routes work" do
    get "/api/v1/me/public_profile", headers: @owner_headers
    assert_response :success
    assert_equal true, json_body["viewer"]["is_owner"]

    patch "/api/v1/me/public_profile", headers: @owner_headers, params: {
      profile: { display_name: "Public Name", profile_visibility: "public",
                 section_visibility: { training: "public", photos: "private" } }
    }, as: :json
    assert_response :success
    assert_equal "Public Name", @profile.reload.display_name
    assert_equal "public", @profile.section_visibility["training"]
    assert_equal "private", @profile.section_visibility["photos"]

    get "/api/v1/me/public_profile/preview", headers: @owner_headers
    assert_response :success
    assert_equal true, json_body["preview"]
    assert_not json_body["profile"].key?("section_visibility")
  end

  test "invalid section visibility is rejected instead of silently changed" do
    patch "/api/v1/me/public_profile", headers: @owner_headers, params: {
      profile: { section_visibility: { photos: "friends" } }
    }, as: :json
    assert_response :unprocessable_entity
    assert json_body["errors"].any?
  end

  test "history entries are owner CRUD only and retain self reported provenance" do
    get "/api/v1/me/public_profile/history_entries", headers: json_headers
    assert_response :unauthorized

    post "/api/v1/me/public_profile/history_entries", headers: @owner_headers, params: {
      profile_history_entry: { player_profile_id: @player.id, kind: "team",
        title: "My Team", visibility: "public", starts_on: "2026-01-01" }
    }, as: :json
    assert_response :created
    entry_id = json_body.dig("profile_history_entry", "id")
    assert_equal "self_reported", json_body.dig("profile_history_entry", "source")

    patch "/api/v1/me/public_profile/history_entries/#{entry_id}", headers: @owner_headers,
      params: { profile_history_entry: { title: "Updated Team" } }, as: :json
    assert_response :success
    assert_equal "Updated Team", json_body.dig("profile_history_entry", "title")

    delete "/api/v1/me/public_profile/history_entries/#{entry_id}", headers: @stranger_headers
    assert_response :not_found

    delete "/api/v1/me/public_profile/history_entries/#{entry_id}", headers: @owner_headers
    assert_response :no_content
  end

  test "owner cannot attach history to another accounts profile" do
    post "/api/v1/me/public_profile/history_entries", headers: @stranger_headers, params: {
      profile_history_entry: { player_profile_id: @player.id, kind: "team",
        title: "Stolen Team", visibility: "public" }
    }, as: :json
    assert_response :forbidden
  end

  test "admin and curator can inspect a private profile" do
    @profile.update!(profile_visibility: "private")
    _session, admin_headers = sign_in_with_api_token(users(:two))
    _session, curator_headers = sign_in_with_api_token(users(:four))
    get "/api/v1/profiles/#{@account.slug}", headers: admin_headers
    assert_response :success
    get "/api/v1/profiles/#{@account.slug}", headers: curator_headers
    assert_response :success
  end

  test "public read kill switch does not disable owner management" do
    AppSetting.set!("public_profiles_enabled", false)
    get "/api/v1/profiles/#{@account.slug}", headers: json_headers
    assert_response :not_found
    get "/api/v1/me/public_profile", headers: @owner_headers
    assert_response :success
  ensure
    AppSetting.set!("public_profiles_enabled", true)
  end
end
