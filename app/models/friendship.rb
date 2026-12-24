# A friend request between two Accounts and its outcome (IDENTITY-277).
#
# One row per request attempt keeps the full history: pending → accepted or
# declined (recipient's decision) or cancelled (requester's decision), and an
# accepted friendship can later be ended by either friend. The 30-day re-request
# cooldown after a decline is derived from this history (see
# Friendships::CreateRequest), not from a flag.
#
# At most ONE pending or accepted relationship may exist between two accounts,
# in either direction. That invariant is protected by the canonical unordered
# pair (account_a_id/account_b_id, LEAST/GREATEST of the account ids — pinned by
# check constraints) and a single partial unique index on the active statuses —
# see the migration. The {.no_active_relationship} validation mirrors it for
# friendly errors.
class Friendship < ApplicationRecord
  STATUSES = %w[pending accepted declined cancelled ended].freeze
  ACTIVE_STATUSES = %w[pending accepted].freeze

  # Confirmed product rule (issue #277 §3.2): a declined request can be retried
  # 30 days later. Cancelling is NOT a decline and never starts a cooldown.
  DECLINE_COOLDOWN = 30.days

  belongs_to :requester_account, class_name: "Account"
  belongs_to :recipient_account, class_name: "Account"

  validates :status, inclusion: { in: STATUSES }
  validate :accounts_must_differ
  validate :no_active_relationship, on: :create

  before_validation :set_canonical_pair

  scope :active, -> { where(status: ACTIVE_STATUSES) }
  scope :pending, -> { where(status: "pending") }
  scope :accepted, -> { where(status: "accepted") }
  scope :declined, -> { where(status: "declined") }

  # Every friendship row between the two accounts, regardless of direction.
  # Uses the canonical unordered pair columns.
  scope :between, ->(one, other) {
    where(account_a_id: [one.id, other.id].min, account_b_id: [one.id, other.id].max)
  }

  scope :by_recency, -> { order(created_at: :desc) }

  class << self
    def active_between(one, other)
      between(one, other).active
    end

    def accepted_between(one, other)
      between(one, other).accepted.exists?
    end

    def pending_between(one, other)
      between(one, other).pending
    end

    # The most recent declined request the given account sent to the other one.
    # Direction matters by design: if B declined A's request, A must wait, but
    # B remains free to send their own request to A.
    def latest_decline_sent_by(requester, recipient)
      where(requester_account_id: requester.id, recipient_account_id: recipient.id, status: "declined")
        .where.not(responded_at: nil)
        .order(responded_at: :desc)
        .first
    end
  end

  def pending?   = status == "pending"
  def accepted?  = status == "accepted"
  def declined?  = status == "declined"
  def cancelled? = status == "cancelled"
  def ended?     = status == "ended"

  def involves?(account)
    account.present? && [requester_account_id, recipient_account_id].include?(account.id)
  end

  # The account on the other side of the relationship from the given account.
  def other_account_for(account)
    requester_account_id == account&.id ? recipient_account : requester_account
  end

  # Can `account` send a new request to `other` right now? False while an active
  # relationship exists (any direction) or while the 30-day decline cooldown for
  # a request this account sent is still running. Blocking is checked separately
  # by the service (blocks can be added/removed after this row was declined).
  def self.request_allowed?(requester:, recipient:)
    return false if active_between(requester, recipient).exists?

    last_decline = latest_decline_sent_by(requester, recipient)
    last_decline.nil? || last_decline.responded_at <= DECLINE_COOLDOWN.ago
  end

  private

  def accounts_must_differ
    return if requester_account_id.blank? || recipient_account_id.blank?
    return unless requester_account_id == recipient_account_id

    errors.add(:recipient_account, "cannot be the same as the requester")
  end

  def no_active_relationship
    return if requester_account_id.blank? || recipient_account_id.blank?
    return if Friendship.active_between(requester_account, recipient_account).where.not(id: id).none?

    errors.add(:base, "An active friendship or request already exists between these accounts")
  end

  def set_canonical_pair
    return if requester_account_id.blank? || recipient_account_id.blank?

    self.account_a_id = [requester_account_id, recipient_account_id].min
    self.account_b_id = [requester_account_id, recipient_account_id].max
  end
end
