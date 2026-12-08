require "test_helper"

class Public::ProfilesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @account = accounts(:one)
    @account.update!(slug: "crawler-profile")
    @profile = @account.create_account_profile!(profile_visibility: "public", bio: "Public crawler bio")
  end

  test "public profile has crawler metadata and canonical SPA URL" do
    get "/public_profiles/#{@account.slug}"
    assert_response :success
    assert_match 'property="og:title"', response.body
    assert_match "Public crawler bio", response.body
    assert_match "/profiles/crawler-profile", response.body
    assert_includes response.headers["Cache-Control"], "public"
  end

  test "private profile is not rendered to crawlers" do
    @profile.update!(profile_visibility: "private", bio: "Secret bio")
    get "/public_profiles/#{@account.slug}"
    assert_response :not_found
    assert_not_includes response.body, "Secret bio"
  end
end
