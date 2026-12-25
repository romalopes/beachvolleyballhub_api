# JSON payloads for the Playing Availability Timetable endpoints (IDENTITY-293).
#
# The weekly payload ships the derived grid with per-slot aggregates and
# member names. All availability rows for the requested week load in one query
# and are grouped in memory — no N+1, no request per calendar cell.
module PlayingSchedulesPayloads
  extend ActiveSupport::Concern

  private

  def playing_schedule_owner_payload(schedule)
    owner = schedule.owner
    return nil unless owner

    { id: owner.id, name: owner.name, slug: owner.slug }
  end

  def playing_schedule_summary(schedule)
    {
      id: schedule.id,
      title: schedule.title,
      description: schedule.description,
      status: schedule.status,
      status_label: schedule.status_label,
      owner_type: schedule.owner_type,
      owner: playing_schedule_owner_payload(schedule),
      starts_on: schedule.starts_on&.iso8601,
      open_until_date: schedule.open_until_date&.iso8601,
      timezone: schedule.timezone,
      slot_minutes: schedule.slot_minutes,
      window: {
        starts: schedule.window_starts_at&.strftime("%H:%M"),
        ends: schedule.window_ends_at&.strftime("%H:%M")
      },
      max_participants: schedule.max_participants,
      participants_count: schedule.participants_count,
      is_full: schedule.full?,
      can_edit: can_manage_playing_schedule?(schedule),
      is_participant: schedule.participated_by?(playing_schedule_account),
      created_by: {
        account_id: schedule.created_by_account_id,
        name: schedule.created_by_account.full_name
      },
      created_at: schedule.created_at,
      updated_at: schedule.updated_at
    }
  end

  def playing_schedule_week_payload(schedule, requested_week)
    week_start = schedule.normalized_week_start(requested_week)
    sunday = week_start + 6
    by_key = schedule.playing_availabilities
                     .within_dates(week_start..sunday)
                     .includes(:account)
                     .group_by { |row| [ row.slot_date, row.starts_at ] }
    me = playing_schedule_account&.id

    playing_schedule_summary(schedule).merge(
      week: { start: week_start.iso8601, end: sunday.iso8601 },
      slots: schedule.week_slots(week_start).map do |slot|
        members = (by_key[[ slot[:slot_date], slot[:starts_at] ]] || [])
                  .sort_by(&:account_id)
        tz = schedule.timezone
        {
          slot_date: slot[:slot_date].iso8601,
          starts_at: slot[:starts_at].iso8601,
          ends_at: slot[:ends_at].iso8601,
          # Local wall-clock labels, computed server-side in the schedule's
          # timezone so no client re-derives times across DST boundaries.
          time_label: slot[:starts_at].in_time_zone(tz).strftime("%H:%M"),
          end_label: slot[:ends_at].in_time_zone(tz).strftime("%H:%M"),
          count: members.size,
          mine: me.present? && members.any? { |row| row.account_id == me },
          available: members.map { |row| { account_id: row.account_id, name: row.account.full_name } }
        }
      end
    )
  end
end
