require "test_helper"

class Api::V1::AccountLocationsControllerTest < ActionDispatch::IntegrationTest
  def verified_location!(name: "Test Location", account: nil)
    Location.create!(
      name: name,
      verification_status: "verified",
      verified_at: Time.current,
      source: "test",
      proposed_by_account: account
    )
  end

  def setup
    @account = accounts(:one)
    @other_account = accounts(:two)
    @user = @account.user
    @other_user = @other_account.user

    @session = @user.sessions.create!(api_token: SecureRandom.hex(32), api_token_expires_at: 1.day.from_now)
    @headers = { "Authorization" => "Bearer #{@session.api_token}", "Accept" => "application/json", "Content-Type" => "application/json" }

    @location1 = verified_location!(name: "Bondi Beach")
    @location2 = verified_location!(name: "Manly Beach")
  end

  # Authentication tests
  test "index requires authentication" do
    get "/api/v1/account/locations"
    assert_response :unauthorized
  end

  test "index returns empty array for new account" do
    get "/api/v1/account/locations", headers: @headers
    assert_response :success
    assert_equal [], json_body["account_locations"]
  end
end