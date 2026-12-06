class AccountLocation < ApplicationRecord
  ROLES = %w[origin base current].freeze
  VISIBILITIES = %w[public friends private].freeze

  belongs_to :account
  belongs_to :location

  validates :role, inclusion: { in: ROLES }
  validates :visibility, inclusion: { in: VISIBILITIES }
  validate :location_is_usable
  validate :unique_active_per_account_and_role, on: :create

  scope :active, -> { where(ended_at: nil) }
  scope :by_role, ->(role) { where(role: role) }
  scope :ordered, -> { order(:role, :created_at) }

  # Public scope for public profiles - only public visibility, active only
  scope :publicly_visible, -> { active.where(visibility: "public") }

  def ended?
    ended_at.present?
  end

  def active?
    ended_at.nil?
  end

  def publicly_visible?
    active? && visibility == "public"
  end

  private

  def location_is_usable
    return if location.nil? || account.nil?
    return if location.usable_by?(account)

    errors.add(:location, "is not selectable by this account")
  end

  def unique_active_per_account_and_role
    return if account.nil? || role.nil?

    if AccountLocation.active.where(account: account, role: role).exists?
      errors.add(:role, "has already been taken")
    end
  end
end