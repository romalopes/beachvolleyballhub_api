# A directional block between two Accounts (IDENTITY-277): A blocks B is one
# row (blocker: A, blocked: B) with mutual effects — every social rule treats
# the pair as blocked in BOTH directions via {.blocked_between?}, so the
# restricted account cannot bypass anything by inverting the check.
#
# Blocking's relationship cleanup (ending friendships, cancelling pending
# requests, removing follows in both directions) lives in Accounts::Block and is
# transactional; this model only stores the block. Unblocking deletes the row
# and never restores previous relationships.
class AccountBlock < ApplicationRecord
  belongs_to :blocker_account, class_name: "Account"
  belongs_to :blocked_account, class_name: "Account"

  validate :accounts_must_differ
  validates :blocker_account_id, uniqueness: { scope: :blocked_account_id }

  class << self
    # Is the social graph between the two accounts severed in either direction?
    def blocked_between?(one, other)
      return false if one.nil? || other.nil? || one.id == other.id

      where(blocker_account_id: one.id, blocked_account_id: other.id)
        .or(where(blocker_account_id: other.id, blocked_account_id: one.id))
        .exists?
    end
  end

  private

  def accounts_must_differ
    return if blocker_account_id.blank? || blocked_account_id.blank?
    return unless blocker_account_id == blocked_account_id

    errors.add(:blocked_account, "cannot be the same as the blocker")
  end
end
