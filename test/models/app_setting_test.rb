require "test_helper"

class AppSettingTest < ActiveSupport::TestCase
  setup do
    AppSetting.delete_all
  end

  test "defaults apply when no rows exist" do
    assert_equal true, AppSetting.logs_enabled?
    assert_equal false, AppSetting.use_test_email?
    assert_equal "romalopes@yahoo.com.br", AppSetting.test_email
    assert_equal true, AppSetting.public_profiles_enabled?
  end

  test "logs_enabled? reflects persisted value" do
    AppSetting.set!(:logs_enabled, false)
    assert_equal false, AppSetting.logs_enabled?
    AppSetting.set!(:logs_enabled, true)
    assert_equal true, AppSetting.logs_enabled?
  end

  test "test? and test_email reflect persisted values" do
    AppSetting.set!(:test, true)
    assert_equal true, AppSetting.use_test_email?
    AppSetting.set!(:test_email, "qa@example.com")
    assert_equal "qa@example.com", AppSetting.test_email
  end

  test "boolean casts string values" do
    AppSetting.set!(:test, "false")
    assert_equal false, AppSetting.use_test_email?
    AppSetting.set!(:test, "true")
    assert_equal true, AppSetting.use_test_email?
  end

  test "ordered_all includes unset built-in defaults sorted by key" do
    rows = AppSetting.ordered_all
    assert_equal %w[allowed_appearances analysis_request_crew_account_ids bank_account bank_account_name bank_bsb bank_name logs_enabled public_profiles_enabled test test_email], rows.map(&:key)
    AppSetting.set!(:custom_b, "x")
    AppSetting.set!(:custom_a, "y")
    assert_equal %w[allowed_appearances analysis_request_crew_account_ids bank_account bank_account_name bank_bsb bank_name custom_a custom_b logs_enabled public_profiles_enabled test test_email],
                 AppSetting.ordered_all.map(&:key)
  end

  test "string falls back to default when row is missing" do
    assert_equal "romalopes@yahoo.com.br", AppSetting.string("test_email")
  end

  test "allowed_appearances defaults to all four preferences" do
    assert_equal %w[light dark system automatic], AppSetting.allowed_appearances
  end

  test "allowed_appearances returns the persisted subset in canonical order" do
    AppSetting.set!(:allowed_appearances, "system,light")
    assert_equal %w[light system], AppSetting.allowed_appearances
  end

  test "allowed_appearances falls back to all when stored value is invalid or empty" do
    AppSetting.set!(:allowed_appearances, "")
    assert_equal %w[light dark system automatic], AppSetting.allowed_appearances
    AppSetting.set!(:allowed_appearances, "neon,plasma")
    assert_equal %w[light dark system automatic], AppSetting.allowed_appearances
  end

  test "normalize_appearances accepts an array and filters to known values" do
    assert_equal %w[light dark], AppSetting.normalize_appearances([ "dark", "light", "bogus" ])
  end
end
