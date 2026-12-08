# A one-way follow of one Account by another (IDENTITY-277).
#
# Deliberately simple, like TournamentFollow: unfollowing deletes the row, so a
# follow has no lifecycle history to preserve. What it adds over a plain pair is
# `silenced_at` — the followed account's per-follower social-notification switch
# (the follower keeps following and is never told about it).
class AccountFollow < ApplicationRecord
  belongs_to :follower_account, class_name: "Account"
  belongs_to :followed_account, class_name: "Account"

  validate :accounts_must_differ
  validates :follower_account_id, uniqueness: { scope: :followed_account_id }

  scope :silenced, -> { where.not(silenced_at: nil) }
  scope :unsilenced, -> { where(silenced_at: nil) }
  scope :newest_first, -> { order(created_at: :desc) }

  def silenced?
    silenced_at.present?
  end

  def silence!
    update!(silenced_at: Time.current)
  end

  def unsilence!
    update!(silenced_at: nil)
  end

  private

  def accounts_must_differ
    return if follower_account_id.blank? || followed_account_id.blank?
    return unless follower_account_id == followed_account_id

    errors.add(:followed_account, "cannot be the same as the follower")
  end
end
