# Global application configuration, backed by the app_settings table.
#
# Each setting is a key/value string pair; typed accessors coerce values and
# fall back to defaults when a key has never been set. This keeps feature
# toggles persistable at runtime by admins via the Configuration page
# instead of redeploying.
#
# Settings:
#   "logs_enabled"   — when false, LogService skips persisting audit logs
#                      to the database (file/Rails logs are unaffected).
#                      Exposed as "logs_saved_to_database" in the API.
#   "test"           — when true, every saved audit log triggers an email
#                      notification to the address defined in "test_email".
#   "test_email"     — the recipient address for test-mode notifications.
class AppSetting < ApplicationRecord
  # The appearance preferences a user may pick. The admin controls which of
  # these are allowed via the "allowed_appearances" setting; the SPA enforces
  # the subset (see the theme resolver). Kept here as the canonical order.
  APPEARANCE_PREFERENCES = %w[light dark system automatic].freeze

  # Defaults used when a key has never been persisted.
  DEFAULTS = {
    "logs_enabled" => true,
    "test" => false,
    "test_email" => "romalopes@yahoo.com.br",
    # Runtime kill switch for anonymous public-profile reads. Owner management
    # stays available so users can adjust privacy before re-enabling reads.
    "public_profiles_enabled" => true,
    # Comma-separated Account ids that receive "new analysis request" style
    # notifications (IDENTITY-265). Empty until an admin configures the crew.
    "analysis_request_crew_account_ids" => "",
    # Appearance preferences users may select (comma-separated subset of
    # APPEARANCE_PREFERENCES). Admin-controlled via the Configuration page.
    "allowed_appearances" => APPEARANCE_PREFERENCES.join(","),
    # Bank account details for invoice payments (IDENTITY-265).
    # Fall back to ENV for initial deploy; admins can override via the
    # Configuration page without redeploying.
    "bank_name" => ENV["BANK_NAME"]&.presence || "Beach Volleyball Hub Bank",
    "bank_account_name" => ENV["BANK_ACCOUNT_NAME"]&.presence || "Beach Volleyball Hub",
    "bank_bsb" => ENV["BANK_BSB"]&.presence || "062-000",
    "bank_account" => ENV["BANK_ACCOUNT"]&.presence || "12345678"
  }.freeze

  validates :key, presence: true, uniqueness: true

  # All persisted settings plus built-in defaults that have never been set,
  # ordered by key. Custom rows (no default) read back as "" when missing,
  # so the "Add setting" UI can create them.
  def self.ordered_all
    persisted = order(:key).to_a
    missing = DEFAULTS.keys.reject { |key| persisted.any? { |s| s.key == key } }
    (persisted + missing.map { |key| new(key: key, value: DEFAULTS.fetch(key).to_s) })
      .sort_by(&:key)
  end

  # Audit-trail master switch: when false, LogService skips persisting
  # Log/LogObject rows entirely (file logs are unaffected).
  def self.logs_enabled?
    boolean("logs_enabled")
  end

  def self.public_profiles_enabled?
    boolean("public_profiles_enabled")
  end

  # Appearance preferences the admin allows users to select, in canonical order.
  # Falls back to every preference when unset, empty, or only invalid values
  # were stored, so the appearance control is never left with nothing to pick.
  def self.allowed_appearances
    normalize_appearances(string("allowed_appearances"))
  end

  # Normalises an array or comma-separated list into a canonical, de-duplicated
  # subset of APPEARANCE_PREFERENCES. Returns all preferences when the input
  # yields none (defensive fallback).
  def self.normalize_appearances(values)
    raw =
      if values.is_a?(Array)
        values.map { |v| v.to_s.strip }
      else
        values.to_s.split(",").map(&:strip)
      end
    chosen = APPEARANCE_PREFERENCES.select { |pref| raw.include?(pref) }
    chosen.empty? ? APPEARANCE_PREFERENCES.dup : chosen
  end

  # Test-mode toggle: when true, every saved audit log triggers an email
  # notification to AppSetting.test_email. Reads the "test" key (the toggle
  # admins flip on the Configuration page); "use_test_email" is not a setting
  # key and was a lookup bug that raised KeyError when no row existed.
  def self.use_test_email?
    boolean("test")
  end

  # Recipient address for test-mode email notifications.
  def self.test_email
    string("test_email")
  end

  def self.set!(key, value)
    setting = find_or_initialize_by(key: key.to_s)
    setting.value = value.to_s
    setting.save!
    value
  end

  # Coerces the stored string into a boolean. Accepts booleans as-is so the
  # controller can pass params straight through. A missing row falls back to
  # the default rather than nil (nil would read as "disabled").
  def self.boolean(key)
    raw = find_by(key: key.to_s)&.value
    return DEFAULTS.fetch(key.to_s) if raw.nil?
    return raw unless raw.is_a?(String)

    ActiveModel::Type::Boolean.new.cast(raw)
  rescue ActiveRecord::StatementInvalid
    # Table may not exist yet (e.g. mid-migration boot); default safely.
    DEFAULTS[key.to_s]
  end

  # Returns the stored string value, falling back to the default when the
  # key (or its value) is missing.
  def self.string(key)
    raw = find_by(key: key.to_s)&.value
    return DEFAULTS.fetch(key.to_s) if raw.nil?

    raw
  rescue ActiveRecord::StatementInvalid
    # Table may not exist yet (e.g. mid-migration boot); default safely.
    DEFAULTS[key.to_s]
  end

  # --- Bank account settings for invoices (IDENTITY-265) ------------------

  # Bank name as it should appear on invoices.
  def self.bank_name
    string("bank_name")
  end

  # Account holder name as it should appear on invoices.
  def self.bank_account_name
    string("bank_account_name")
  end

  # BSB (Bank State Branch) number for Australian bank transfers.
  def self.bank_bsb
    string("bank_bsb")
  end

  # Account number for the bank account.
  def self.bank_account
    string("bank_account")
  end

  # Returns all bank account details as a hash for easy passing to the PDF generator.
  def self.bank_details
    {
      name: bank_name,
      account_name: bank_account_name,
      bsb: bank_bsb,
      account: bank_account
    }
  end
end
