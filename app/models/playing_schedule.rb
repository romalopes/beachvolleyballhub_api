# A shared weekly Playing Availability Timetable owned by exactly one Group or
# one Organisation (plan §4.2 — Option B).
#
# The schedule is the *configuration* of a timetable: owner, daily time window,
# slot granularity, timezone. The grid is derived — `week_slots` materialises
# the local slots for a week and converts them to UTC instants, so a slot's
# identity is `(slot_date, starts_at)` in UTC and a DST transition shifts
# instants without ever moving the local slot a member meant.
#
# The optional `max_participants` cap is API-enforced (plan §4.4): a participant
# is an account with at least one availability record; enforcement is
# transactional (see PlayingScheduleAvailabilities).
class PlayingSchedule < ApplicationRecord
  STATUSES = %w[open closed].freeze
  DEFAULT_SLOT_MINUTES = 60
  MAX_SLOT_MINUTES = 240
  DEFAULT_TIMEZONE = "UTC"
  DEFAULT_WINDOW_START = "07:00"
  DEFAULT_WINDOW_END = "23:00"

  belongs_to :group, optional: true
  belongs_to :organisation, optional: true
  belongs_to :created_by_account, class_name: "Account"

  has_many :playing_availabilities, dependent: :destroy, inverse_of: :playing_schedule

  normalizes :title, with: ->(value) { value.strip.presence }

  validates :title, presence: true
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :slot_minutes,
            numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_SLOT_MINUTES }
  validates :max_participants,
            numericality: { only_integer: true, greater_than: 0 },
            allow_nil: true
  validate :exactly_one_owner
  validate :timezone_must_be_recognisable
  validate :window_must_be_ordered
  # Lowering the cap below the people already in would strand them outside a
  # schedule they are already part of; raising is always allowed.
  validate :cap_cannot_go_below_current_participants,
           if: -> { persisted? && will_save_change_to_max_participants? && max_participants.present? }

  scope :open, -> { where(status: "open") }
  scope :closed, -> { where(status: "closed") }
  scope :ordered, -> { order(:starts_on, :id) }

  def open? = status == "open"

  def closed? = status == "closed"

  def status_label = status.capitalize

  def owner = group || organisation

  def owner_type = group_id.present? ? "group" : "organisation"

  def timezone_object
    TZInfo::Timezone.get(timezone)
  end

  # The Monday of the week containing `date` (Monday-first weeks).
  def self.week_start_for(date)
    date = Date.parse(date.to_s) if date.is_a?(String)
    date - (date.cwday - 1)
  end

  # Clamps navigation so it never goes before the schedule's first week.
  def normalized_week_start(date)
    [ self.class.week_start_for(date), self.class.week_start_for(starts_on) ].max
  end

  def week_dates(week_start)
    week = self.class.week_start_for(week_start)
    (0..6).map { |offset| week + offset }
  end

  # Each day's window from `window_starts_at` (inclusive) to `window_ends_at`
  # (exclusive) in `slot_minutes` steps, carrying UTC instants. A slot whose
  # start or end wall-clock time a DST spring-forward skips has no instant to
  # name and is omitted for that date.
  def week_slots(week_start)
    tz = timezone_object
    week_dates(week_start).flat_map { |date| slots_for_date(date, tz) }
  end

  def slots_for_date(date, tz = timezone_object)
    window_end = window_ends_at.seconds_since_midnight
    slot_seconds = window_starts_at.seconds_since_midnight
    slots = []
    while slot_seconds < window_end
      end_seconds = [ slot_seconds + slot_minutes * 60, window_end ].min
      begin
        slots << {
          slot_date: date,
          starts_at: local_time_for_seconds(tz, date, slot_seconds),
          ends_at: local_time_for_seconds(tz, date, end_seconds)
        }
      rescue TZInfo::PeriodNotFound
        # A DST spring-forward ate this wall-clock time; skip it.
      end
      slot_seconds += slot_minutes * 60
    end
    slots
  end

  # The `[slot_date, starts_at]` identities a week offers; submissions are
  # validated against this set so a client cannot invent a slot.
  def week_slot_keys(week_start)
    week_slots(week_start).map { |slot| [ slot[:slot_date], slot[:starts_at] ] }
  end

  # Distinct accounts holding at least one availability record. A COUNT query,
  # not a counter cache: the availability service recounts inside its row lock.
  def participants_count
    playing_availabilities.select(:account_id).distinct.count
  end

  def full?
    max_participants.present? && participants_count >= max_participants
  end

  def participated_by?(account)
    return false if account.nil?

    playing_availabilities.exists?(account_id: account.id)
  end

  # Grid settings may change only while nobody has answered: rows are
  # identified by the instants the original settings produced.
  def slot_settings_locked?
    playing_availabilities.exists?
  end

  private

  def exactly_one_owner
    owned = [ group_id.present?, organisation_id.present? ].count(true)
    return if owned == 1

    errors.add(:base, "A playing schedule must belong to exactly one group or one organisation")
  end

  def timezone_must_be_recognisable
    return if timezone.blank?

    TZInfo::Timezone.get(timezone)
  rescue TZInfo::InvalidTimezoneIdentifier
    errors.add(:timezone, "is not a recognised IANA timezone")
  end

  def window_must_be_ordered
    return if window_starts_at.blank? || window_ends_at.blank?
    return if window_starts_at < window_ends_at

    errors.add(:window_ends_at, "must be after the window start (overnight windows are not supported)")
  end

  def cap_cannot_go_below_current_participants
    current = participants_count.to_i
    return if max_participants.to_i >= current

    errors.add(:max_participants,
               "cannot be lower than the number of current participants (#{current})")
  end

  # A window-end remainder that is not a whole slot still needs its instants
  # built from seconds rather than a Time#hour roll-over.
  def local_time_for_seconds(tz, date, seconds)
    tz.local_time(date.year, date.month, date.day, (seconds / 3600).to_i, ((seconds % 3600) / 60).to_i)
  end
end
