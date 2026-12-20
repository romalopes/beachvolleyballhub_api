require "test_helper"

class Api::V1::AppearanceControllerTest < ActionDispatch::IntegrationTest
  setup do
    AppSetting.delete_all
  end

  test "guest can read the default allowed appearances" do
    get "/api/v1/appearance"
    assert_response :success
    body = JSON.parse(response.body)
    assert_equal %w[light dark system automatic], body["allowed"]
  end

  test "returns the admin-configured subset in canonical order" do
    AppSetting.set!(:allowed_appearances, "system,light")
    get "/api/v1/appearance"
    assert_response :success
    assert_equal %w[light system], JSON.parse(response.body)["allowed"]
  end
end
