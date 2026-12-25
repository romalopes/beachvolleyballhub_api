# Application identity and owner of private contact details and volleyball
# profiles. Authentication credentials and role assignments remain on User.
class Account < ApplicationRecord
  include Sluggable
  include SocialGraph

  belongs_to :user
  has_one :account_address, dependent: :destroy
  has_one :account_profile, dependent: :destroy
  after_create :create_default_account_profile
  has_one :contact_detail, inverse_of: :account, dependent: :destroy, autosave: true
  has_many :player_profiles, dependent: :restrict_with_error
  has_many :profile_history_entries, through: :player_profiles
  has_many :coach_profiles, dependent: :restrict_with_error
  has_many :organisation_memberships, dependent: :restrict_with_error
  has_many :profile_organisation_memberships, as: :memberable, class_name: "OrganisationMembership", dependent: :restrict_with_error
  has_many :group_memberships, dependent: :restrict_with_error
  has_many :organisations, through: :organisation_memberships
  has_many :groups, through: :group_memberships
  has_many :tournament_follows, dependent: :destroy
  # The organisation watchlist bookmark. A follow is not a membership — see
  # OrganisationFollow — so it is destroyed with the account without touching
  # the membership history other records may quote.
  has_many :organisation_follows, dependent: :destroy
    has_many :weather_share_snapshots, dependent: :destroy
    has_many :analysis_requests, dependent: :restrict_with_error
    has_many :videos, through: :user

  # Messaging (IDENTITY-291). Participation rows are the account's own state and
  # go with it; sent messages and authored announcements are shared history the
  # other side still sees, so they restrict deletion rather than cascade.
  has_many :conversation_participants, dependent: :destroy
  has_many :conversations, through: :conversation_participants
  has_many :sent_messages, class_name: "Message", foreign_key: :sender_id,
                           dependent: :restrict_with_error, inverse_of: :sender
  has_many :authored_group_announcements, class_name: "GroupAnnouncement",
           foreign_key: :author_id, dependent: :restrict_with_error,
           inverse_of: :author

  # Playing Availability (IDENTITY-293). Availability rows are the account's
  # own state and go with it; schedules it created are shared content whose
  # deletion must not cascade silently.
  has_many :playing_availabilities, dependent: :destroy
  has_many :created_playing_schedules, class_name: "PlayingSchedule",
           foreign_key: :created_by_account_id, dependent: :restrict_with_error,
           inverse_of: :created_by_account

  # In-app notifications addressed to this account, and its channel switches.
  # A preference row is optional: its absence means the column defaults.
  has_many :notifications, dependent: :destroy
  has_one :notification_preference, dependent: :destroy
  has_one :weather_advisor_preference, dependent: :destroy
  has_many :weather_advisor_location_preferences, dependent: :destroy
  has_many :account_locations, dependent: :destroy
  has_many :active_account_locations,
           -> { where(ended_at: nil) },
           class_name: "AccountLocation"

  # Billing (IDENTITY-116). A personal Account is the billable owner of Player and
  # Coach subscriptions. Billing records are deliberately *not* cascaded from the
  # account: a paying customer's invoices and lifecycle history must never vanish
  # because a profile row was deleted.
  has_one :billing_customer, as: :billable, class_name: "BillingCustomer",
                             dependent: :restrict_with_error
  has_one :billing_subscription, as: :billable, class_name: "BillingSubscription",
                                 dependent: :restrict_with_error
  has_many :subscription_histories, as: :billable, class_name: "SubscriptionHistory",
                                    dependent: :restrict_with_error

  accepts_nested_attributes_for :account_address, reject_if: :all_blank

  %i[first_name last_name email phone date_of_birth].each do |field|
    define_method(field) { contact_detail&.public_send(field) }
    define_method(:"#{field}=") do |value|
      build_contact_detail unless contact_detail
      contact_detail.public_send(:"#{field}=", value)
    end
  end

  def full_name
    [ first_name, last_name ].compact.join(" ")
  end

  source_column :full_name

  before_validation :ensure_contact_detail
  validates :contact_detail, presence: true
  validates :user_id, uniqueness: true

  def claimed? = user_id.present?

  def has_role?(name) = user&.has_role?(name) || false
  def admin? = has_role?(:admin)
  def curator? = has_role?(:curator)
  def coach? = has_role?(:coach)
  def player? = has_role?(:player)

  private

  def ensure_contact_detail
    return if contact_detail

    contact = build_contact_detail
    # Legacy programmatic account creation may not provide contact details.
    # Signup always does; this fallback keeps old records valid without adding a
    # second name field to User.
    contact.first_name = user&.email_address.to_s.split("@", 2).first.presence if contact.first_name.blank?
    contact.email = user.email_address if contact.email.blank? && user&.email_address.present?
  end

  def create_default_account_profile
    create_account_profile!(profile_visibility: "public")
  end
end
