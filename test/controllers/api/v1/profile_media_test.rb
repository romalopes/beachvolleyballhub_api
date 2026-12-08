require "test_helper"

class Api::V1::ProfileMediaTest < ActionDispatch::IntegrationTest
  setup do
    @account = accounts(:one)
    @account.update!(slug: "public-media-test")
    @profile = @account.create_account_profile!(profile_visibility: "public")
    _session, @headers = sign_in_with_api_token(@account.user)
    _session, @stranger_headers = sign_in_with_api_token(accounts(:two).user)
  end

  test "owner uploads a photo and only public photos are listed anonymously" do
    post "/api/v1/me/public_profile/photos", headers: @headers, params: {
      image: fixture_file_upload("sample.png", "image/png"),
      profile_photo: { caption: "Final point", visibility: "private" }
    }
    assert_response :created
    photo_id = json_body.dig("photo", "id")
    assert_equal "private", json_body.dig("photo", "visibility")

    get "/api/v1/profiles/#{@account.slug}/photos", headers: json_headers
    assert_response :success
    assert_empty json_body["photos"]

    patch "/api/v1/me/public_profile/photos/#{photo_id}", headers: @headers,
      params: { profile_photo: { visibility: "public", featured: true } }, as: :json
    assert_response :success
    assert_equal true, json_body.dig("photo", "featured")

    get "/api/v1/profiles/#{@account.slug}/photos", headers: json_headers
    assert_equal [ photo_id ], json_body["photos"].map { |photo| photo["id"] }
    assert_not json_body["photos"].first.key?("signed_url")

    get "/api/v1/profiles/#{@account.slug}/photos/#{photo_id}/image", headers: json_headers
    assert_response :success
    assert_equal "image/png", response.media_type
  end

  test "private photo bytes are hidden from strangers and available to owner" do
    photo = @profile.profile_photos.build(caption: "Private", visibility: "private")
    photo.image.attach(fixture_file_upload("sample.png", "image/png"))
    photo.save!

    get "/api/v1/profiles/#{@account.slug}/photos/#{photo.id}/image", headers: json_headers
    assert_response :not_found
    get "/api/v1/profiles/#{@account.slug}/photos/#{photo.id}/image", headers: @stranger_headers
    assert_response :not_found
    get "/api/v1/profiles/#{@account.slug}/photos/#{photo.id}/image", headers: @headers
    assert_response :success
  end

  test "photo upload validates content type" do
    post "/api/v1/me/public_profile/photos", headers: @headers, params: {
      image: fixture_file_upload("notes.txt", "text/plain"),
      profile_photo: { visibility: "public" }
    }
    assert_response :unprocessable_entity
    assert json_body["errors"].any? { |message| message.include?("JPEG") }
  end

  test "owner attaches existing video infrastructure and public sees only shared published references" do
    post "/api/v1/me/public_profile/videos", headers: @headers, params: {
      video: { source_url: "https://www.youtube.com/watch?v=publicpro01", title: "Championship", visibility: "public" },
      reference: { title: "Final" }
    }, as: :json
    assert_response :created
    reference_id = json_body.dig("video", "id")
    assert_equal "Final", json_body.dig("video", "title")
    assert_equal "youtube", json_body.dig("video", "video", "provider")

    get "/api/v1/profiles/#{@account.slug}/videos", headers: json_headers
    assert_response :success
    assert_equal [ reference_id ], json_body["videos"].map { |video| video["id"] }

    patch "/api/v1/me/public_profile/videos/#{reference_id}", headers: @headers,
      params: { video: { visibility: "private" }, reference: { title: "Private final" } }, as: :json
    assert_response :success
    get "/api/v1/profiles/#{@account.slug}/videos", headers: json_headers
    assert_empty json_body["videos"]

    delete "/api/v1/me/public_profile/videos/#{reference_id}", headers: @stranger_headers, as: :json
    assert_response :not_found
    delete "/api/v1/me/public_profile/videos/#{reference_id}", headers: @headers, as: :json
    assert_response :no_content
  end
end
