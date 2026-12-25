# One member's availability for one slot of one Playing Schedule, keyed on the
# participating Account. A slot is identified by the schedule-local
# `slot_date` plus the UTC instant the slot starts, so the same local slot is
# one row no matter which timezone a viewer reads it from, and daylight-saving
# transitions change instants without changing slot identity.
#
# Rows are state, not history: re-marking a slot replaces the row (unique index
# across all rows), and removing the last record frees the member's participant
# place (plan §4.4).
class PlayingAvailability < ApplicationRecord
  belongs_to :playing_schedule, inverse_of: :playing_availabilities
  belongs_to :account

  validates :slot_date, presence: true
  validates :starts_at, :ends_at, presence: true
  validate :ends_after_start

  # Nice reporting for a collision the database's unique index already prevents.
  validates :starts_at, uniqueness: { scope: [ :playing_schedule_id, :account_id, :slot_date ] }

  scope :within_dates, ->(dates) { where(slot_date: dates) }

  def ends_after_start
    return if starts_at.blank? || ends_at.blank?
    return if ends_at > starts_at

    errors.add(:ends_at, "must be after the slot starts")
  end
end
