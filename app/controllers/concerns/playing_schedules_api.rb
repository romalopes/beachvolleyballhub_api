# Authorization gates for the Playing Availability Timetable endpoints
# (IDENTITY-293).
#
# Eligibility is membership, resolved with the same subject scopes the rest of
# the app uses (an account counts through its linked Player/Coach profiles):
# an active member of the owning Group for group schedules, an active member of
# the owning Organisation for organisation schedules. Curators and admins are
# site oversight and may read and manage everywhere. The hidden-record contract
# applies everywhere: callers with no relationship get a 404, never a 403 that
# would confirm existence.
module PlayingSchedulesApi
  extend ActiveSupport::Concern

  # Grid settings that may only change while the schedule has no answers yet.
  SLOT_SETTING_KEYS = %i[slot_minutes window_starts_at window_ends_at timezone starts_on].freeze

  private

  def playing_schedule_account
    Current.user&.account
  end

  def playing_schedule_oversight?
    Current.user&.admin? || Current.user&.curator?
  end

  def can_read_playing_schedule?(schedule)
    return true if playing_schedule_oversight?
    return false unless active_member_of_owner?(schedule)

    if schedule.group_id.present?
      # A private group still shows its own members their schedules;
      # `visible_to_user?` is the group's own presentation rule.
      schedule.group.visible_to_user?(Current.user)
    else
      true
    end
  end

  def active_member_of_owner?(schedule)
    if schedule.group_id.present?
      GroupMembership.active.for_user_subjects(Current.user)
                     .where(group_id: schedule.group_id).exists?
    elsif schedule.organisation_id.present?
      OrganisationMembership.active.for_user_subjects(Current.user)
                            .where(organisation_id: schedule.organisation_id).exists?
    else
      false
    end
  end

  # Management = the creator, the owner-side managers (group owner;
  # organisation owner/administrators, account- or profile-keyed), and site
  # oversight. Ordinary members respond to schedules but never manage them.
  def can_manage_playing_schedule?(schedule)
    return false if Current.user.nil?
    return true if playing_schedule_oversight?

    account = playing_schedule_account
    return true if account && schedule.created_by_account_id == account.id

    if schedule.group_id.present?
      schedule.group.owner?(Current.user)
    elsif schedule.organisation_id.present?
      account.present? && OrganisationMembership.active.manageable
                                                .for_account(account)
                                                .where(organisation_id: schedule.organisation_id)
                                                .exists?
    else
      false
    end
  end

  def authorize_playing_schedule_reader!
    return if can_read_playing_schedule?(@playing_schedule)

    render json: { error: "Not found" }, status: :not_found
  end

  # 404 for callers the schedule must stay hidden from, 403 for members who
  # may read but not manage — the app-wide authorization contract.
  def authorize_playing_schedule_manager!
    if can_read_playing_schedule?(@playing_schedule)
      return if can_manage_playing_schedule?(@playing_schedule)

      render json: { error: "Forbidden" }, status: :forbidden
    else
      render json: { error: "Not found" }, status: :not_found
    end
  end

  def require_playing_schedule_account!
    return if playing_schedule_account

    render json: { errors: [ "Your account is not ready to record availability." ] },
           status: :unprocessable_entity
    nil
  end

  def parse_playing_schedule_week!
    week = params[:week].presence
    return PlayingSchedule.week_start_for(Date.current) if week.blank?

    Date.parse(week)
  rescue Date::Error
    render json: { errors: [ "week must be a date (a Monday is recommended)" ] },
           status: :unprocessable_entity
    nil
  end

  def availability_slots_params
    Array(params[:slots]).map do |slot|
      { slot_date: slot[:slot_date], starts_at: slot[:starts_at] }
    end
  end
end
