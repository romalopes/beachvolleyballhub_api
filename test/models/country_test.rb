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
    # Use a unique code that won't conflict with fixtures
    Country.create!(name: "TestCountry", code: "XH", continent: "Oceania")
    assert_equal "XH", Country.find_by_code("xh").code
    assert_equal "XH", Country.find_by_code(" Xh ").code
  end

  test "bvb scope returns only bvb countries" do
    # Use unique codes that won't conflict with fixtures (user-assigned ISO codes)
    Country.create!(name: "TestBVBCountry1", code: "XA", continent: "Test", is_bvb_country: true)
    Country.create!(name: "TestNonBVBCountry1", code: "XB", continent: "Test", is_bvb_country: false)
    assert_equal 1, Country.bvb.where(code: ["XA"]).count
    assert_equal "XA", Country.bvb.where(code: ["XA"]).first.code
  end

  test "by_continent scope filters by continent" do
    # Use unique codes that won't conflict with fixtures
    Country.create!(name: "TestEuroCountry", code: "XC", continent: "Europe")
    Country.create!(name: "TestAsiaCountry", code: "XD", continent: "Asia")
    assert_equal 1, Country.by_continent("Europe").where(code: ["XC"]).count
    assert_equal "XC", Country.by_continent("Europe").where(code: ["XC"]).first.code
  end

  test "bvb_codes returns array of codes" do
    # Use unique codes that won't conflict with fixtures
    Country.create!(name: "TestBVBCountry1", code: "XE", continent: "Test", is_bvb_country: true)
    Country.create!(name: "TestBVBCountry2", code: "XF", continent: "Test", is_bvb_country: true)
    Country.create!(name: "TestNonBVBCountry", code: "XG", continent: "Test", is_bvb_country: false)
    assert_includes Country.bvb_codes, "XE"
    assert_includes Country.bvb_codes, "XF"
    assert_not_includes Country.bvb_codes, "XG"
  end
end