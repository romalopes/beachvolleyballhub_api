require "test_helper"

class Api::V1::CountriesControllerTest < ActionDispatch::IntegrationTest
  test "should get index" do
    get "/api/v1/countries"
    assert_response :success
    json = JSON.parse(response.body)
    assert_includes json, "countries"
    assert json["countries"].is_a?(Array)
  end
end


