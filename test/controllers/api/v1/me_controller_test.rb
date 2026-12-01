require "test_helper"

# GET /me feeds the Identity page, which lists the caller's player profiles and
# now surfaces merges: a merged row must name the canonical profile it points to
# so the SPA can link there instead of showing a stale standalone profile.
class Api::V1::MeControllerTest < ActionDispatch::IntegrationTest
  setup do
    @account = accounts(:one)
    @merged = player_profiles(:john_player)
    @canonical = player_profiles(:pedro_player)
  end

  test "me exposes the merge target and timestamp for merged player profiles" do
    @canonical.update_columns(account_id: @account.id)
    @merged.update_columns(
      status: "archived",
      archived_at: Time.current,
      merged_into_profile_id: @canonical.id,
      merged_at: Time.current,
      merged_by_account_id: @account.id
    )

    sign_in_as(@account.user)
    get "/api/v1/me"
    assert_response :success

    profiles = JSON.parse(response.body).fetch("player_profiles")

    merged_row = profiles.find { |row| row.fetch("id") == @merged.id }
    assert_equal @canonical.id, merged_row.fetch("merged_into_profile_id")
    assert_not_nil merged_row.fetch("merged_at")

    canonical_row = profiles.find { |row| row.fetch("id") == @canonical.id }
    assert_nil canonical_row.fetch("merged_into_profile_id")
    assert_nil canonical_row.fetch("merged_at")
  end
end
