require "test_helper"

class Api::V1::Admin::CountriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:two)   # coach + admin
    @player = users(:one)  # player role only
  end

  test "unauthenticated requests are unauthorized" do
    get "/api/v1/admin/countries"
    assert_response :unauthorized
  end

  test "non-admins are forbidden" do
    sign_in_as(@player)
    get "/api/v1/admin/countries"
    assert_response :forbidden
  end

  test "admin lists countries with pagination meta and counts" do
    sign_in_as(@admin)
    get "/api/v1/admin/countries"
    assert_response :success

    body = JSON.parse(response.body)
    assert body["countries"].is_a?(Array)
    assert_equal 25, body["meta"]["per_page"]
    assert body["meta"]["total"] >= 6
    assert_operator body["meta"]["total_pages"], :>=, 1

    argentina = body["countries"].find { |c| c["code"] == "AR" }
    assert_equal "Argentina", argentina["name"]
    assert_equal "South America", argentina["continent"]
    assert argentina["is_bvb_country"]
    assert_equal 0, argentina["organisation_count"]
    assert_equal 0, argentina["location_count"]
  end

  test "index filters by search term" do
    sign_in_as(@admin)
    get "/api/v1/admin/countries", params: { q: "aust" }

    names = JSON.parse(response.body)["countries"].map { |c| c["name"] }
    assert_includes names, "Australia"
    assert_includes names, "Austria"
    assert_not_includes names, "Croatia"
  end

  test "index filters and sorts by bvb flag" do
    sign_in_as(@admin)
    get "/api/v1/admin/countries",
        params: { is_bvb_country: true, sort: "code", order: "desc", per_page: 5 }

    body = JSON.parse(response.body)
    codes = body["countries"].map { |c| c["code"] }
    assert codes.any?
    assert codes.all? { |code| Country.find_by(code: code).is_bvb_country }
    assert_equal codes.sort.reverse, codes
    assert_not_includes codes, "HR" # Croatia is not a BVB nation in fixtures
  end

  test "index filters countries with organisations" do
    Organisation.create!(
      name: "Aussie Federation",
      slug: "aussie-federation",
      organisation_type: "national_federation",
      classification: "official",
      status: "active",
      created_by_account: accounts(:two),
      represented_country: countries(:australia),
    )

    sign_in_as(@admin)
    get "/api/v1/admin/countries", params: { has_organisations: true }

    list = JSON.parse(response.body)["countries"]
    assert_equal [ "Australia" ], list.map { |c| c["name"] }
    assert_equal 1, list.first["organisation_count"]
  end

  test "index filters countries with locations" do
    Location.create!(name: "Bondi Beach", country: countries(:australia))

    sign_in_as(@admin)
    get "/api/v1/admin/countries", params: { has_locations: true }

    list = JSON.parse(response.body)["countries"]
    assert_equal [ "Australia" ], list.map { |c| c["name"] }
    assert_equal 1, list.first["location_count"]
  end

  test "admin creates a country" do
    sign_in_as(@admin)
    post "/api/v1/admin/countries",
         params: { country: { name: "Atlantis", code: "AA", continent: "Oceania", flag_emoji: "🌊", is_bvb_country: true } }

    assert_response :created
    country = Country.find_by(name: "Atlantis")
    assert_not_nil country
    assert country.is_bvb_country
  end

  test "create with invalid attributes returns unprocessable entity" do
    sign_in_as(@admin)
    post "/api/v1/admin/countries",
         params: { country: { name: "Badland", code: "BAD", continent: "Nowhere" } }

    assert_response :unprocessable_entity
    assert Country.where(name: "Badland").or(Country.where(code: "BAD")).none?
  end

  test "non-admins cannot create" do
    sign_in_as(@player)
    post "/api/v1/admin/countries",
         params: { country: { name: "Nope", code: "NP", continent: "Nowhere" } }

    assert_response :forbidden
    assert_nil Country.find_by(name: "Nope")
  end

  test "admin updates a country" do
    sign_in_as(@admin)
    patch "/api/v1/admin/countries/#{countries(:croatia).id}",
          params: { country: { is_bvb_country: true, name: "Hrvatska" } }

    assert_response :success
    croatia = countries(:croatia)
    assert_equal "Hrvatska", croatia.reload.name
    assert croatia.is_bvb_country
  end

  test "update of a missing country returns not found" do
    sign_in_as(@admin)
    patch "/api/v1/admin/countries/-1", params: { country: { name: "Ghost" } }

    assert_response :not_found
  end

  test "admin deletes a country without associations" do
    sign_in_as(@admin)
    delete "/api/v1/admin/countries/#{countries(:chile).id}"

    assert_response :no_content
    assert_not Country.exists?(countries(:chile).id)
  end

  test "country referenced by a location cannot be deleted" do
    Location.create!(name: "Manly Beach", country: countries(:croatia))

    sign_in_as(@admin)
    delete "/api/v1/admin/countries/#{countries(:croatia).id}"

    assert_response :unprocessable_entity
    assert Country.exists?(countries(:croatia).id)
  end

  test "country represented by an organisation cannot be deleted" do
    Organisation.create!(
      name: "Kiwi Federation",
      slug: "kiwi-federation",
      organisation_type: "national_federation",
      classification: "official",
      status: "active",
      created_by_account: accounts(:two),
      represented_country: countries(:australia),
    )

    sign_in_as(@admin)
    delete "/api/v1/admin/countries/#{countries(:australia).id}"

    assert_response :unprocessable_entity
    assert Country.exists?(countries(:australia).id)
  end

  test "non-admins cannot delete" do
    sign_in_as(@player)
    delete "/api/v1/admin/countries/#{countries(:chile).id}"

    assert_response :forbidden
    assert Country.exists?(countries(:chile).id)
  end
end
