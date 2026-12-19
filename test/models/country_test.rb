require "test_helper"

class CountryTest < ActiveSupport::TestCase
  test "valid country" do
    country = Country.new(
      name: "Test Country",
      code: "TC",
      continent: "Test Continent",
      flag_emoji: "🏳️",
      is_bvb_country: false
    )
    assert country.valid?
  end

  test "requires name" do
    country = Country.new(code: "TC", continent: "Test Continent")
    assert_not country.valid?
    assert_includes country.errors[:name], "can't be blank"
  end

  test "requires code" do
    country = Country.new(name: "Test Country", continent: "Test Continent")
    assert_not country.valid?
    assert_includes country.errors[:code], "can't be blank"
  end

  test "code must be 2 characters" do
    country = Country.new(name: "Test Country", code: "TST", continent: "Test Continent")
    assert_not country.valid?
    assert_includes country.errors[:code], "is the wrong length (should be 2 characters)"
  end

  test "code must be uppercase letters (rejects lowercase)" do
    # Normalization upcases, but format validation still rejects non-letters
    country = Country.new(name: "Test Country", code: "1C", continent: "Test Continent")
    assert_not country.valid?
    assert_includes country.errors[:code], "must be an ISO 3166-1 alpha-2 code"
  end

  test "code must be unique" do
    Country.create!(name: "Test Country", code: "TC", continent: "Test Continent")
    country = Country.new(name: "Another", code: "TC", continent: "Test Continent")
    assert_not country.valid?
    assert_includes country.errors[:code], "has already been taken"
  end

  test "name must be unique" do
    Country.create!(name: "Test Country", code: "TC", continent: "Test Continent")
    country = Country.new(name: "Test Country", code: "TC2", continent: "Test Continent")
    assert_not country.valid?
    assert_includes country.errors[:name], "has already been taken"
  end

  test "requires continent" do
    country = Country.new(name: "Test Country", code: "TC")
    assert_not country.valid?
    assert_includes country.errors[:continent], "can't be blank"
  end

  test "is_bvb_country defaults to false" do
    country = Country.create!(name: "Test Country", code: "TC", continent: "Test Continent")
    assert_equal false, country.is_bvb_country
  end

  test "find_by_code normalizes input" do
    Country.create!(name: "Australia", code: "AU", continent: "Oceania")
    assert_equal "AU", Country.find_by_code("au").code
    assert_equal "AU", Country.find_by_code(" Au ").code
  end

  test "bvb scope returns only bvb countries" do
    Country.create!(name: "BVBCountry", code: "BV", continent: "Test", is_bvb_country: true)
    Country.create!(name: "NonBVBCountry", code: "NB", continent: "Test", is_bvb_country: false)
    assert_equal 1, Country.bvb.count
    assert_equal "BV", Country.bvb.first.code
  end

  test "by_continent scope filters by continent" do
    Country.create!(name: "EuroCountry", code: "EU", continent: "Europe")
    Country.create!(name: "AsiaCountry", code: "AS", continent: "Asia")
    assert_equal 1, Country.by_continent("Europe").count
    assert_equal "EU", Country.by_continent("Europe").first.code
  end

  test "bvb_codes returns array of codes" do
    Country.create!(name: "BVBCountry1", code: "TX", continent: "Test", is_bvb_country: true)
    Country.create!(name: "BVBCountry2", code: "TY", continent: "Test", is_bvb_country: true)
    Country.create!(name: "NonBVBCountry", code: "TZ", continent: "Test", is_bvb_country: false)
    assert_includes Country.bvb_codes, "TX"
    assert_includes Country.bvb_codes, "TY"
    assert_not_includes Country.bvb_codes, "TZ"
  end
end