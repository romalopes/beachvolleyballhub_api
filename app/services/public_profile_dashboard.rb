# Aggregates only the records returned by the portfolio endpoints. The service
# deliberately does not maintain a second visibility implementation: totals,
# charts, and date ranges therefore reconcile with the visible timeline.
class PublicProfileDashboard
  def initialize(profile:, viewer: nil)
    @profile = profile
    @viewer = viewer
  end

  def call
    player_entries = role_present?(:player) ? @profile.player_portfolio(@viewer) : []
    coach_entries = role_present?(:coach) ? @profile.coach_portfolio(@viewer) : []

    {
      roles: dashboard_roles(player_entries, coach_entries),
      player: role_present?(:player) ? role_summary(player_entries, :player) : nil,
      coach: role_present?(:coach) ? role_summary(coach_entries, :coach) : nil,
      totals: totals(player_entries + coach_entries),
      public_locations_count: @profile.public_locations.size
    }
  end

  private

  def role_present?(role)
    profiles = role == :player ? @profile.account&.player_profiles : @profile.account&.coach_profiles
    profiles&.active&.where(merged_into_profile_id: nil)&.exists? || false
  end

  def dashboard_roles(player_entries, coach_entries)
    roles = []
    roles << "player" if role_present?(:player)
    roles << "coach" if role_present?(:coach)
    roles
  end

  def role_summary(entries, role)
    summary = totals(entries)
    summary[:skill_levels] = skill_levels(role)
    summary
  end

  def totals(entries)
    dated_years = entries.filter_map { |entry| entry_year(entry) }
    {
      total: entries.size,
      official: entries.count { |entry| entry[:source] == "official" },
      self_reported: entries.count { |entry| entry[:source] == "self_reported" },
      by_kind: entries.group_by { |entry| entry[:kind] }.transform_values(&:size),
      by_source: entries.group_by { |entry| entry[:source] }.transform_values(&:size),
      activity_by_year: dated_years.tally.sort.to_h,
      earliest_year: dated_years.min,
      latest_year: dated_years.max,
      upcoming: entries.count { |entry| future_entry?(entry) }
    }
  end

  def entry_year(entry)
    date = entry_date(entry)
    date&.year
  end

  def future_entry?(entry)
    date = entry_date(entry)
    date.present? && date > Date.current
  end

  def entry_date(entry)
    value = entry[:starts_on]
    return value.to_date if value.respond_to?(:to_date)
    Date.iso8601(value.to_s) if value.present?
  rescue ArgumentError
    nil
  end

  def skill_levels(role)
    return [] unless role == :player

    @profile.account.player_profiles.active.where(merged_into_profile_id: nil)
            .where.not(official_skill_level: nil)
            .order(Arel.sql("is_primary DESC NULLS LAST"), :id)
            .map do |player|
      {
        player_profile_id: player.id,
        display_name: player.display_name,
        level: player.official_skill_level,
        score: player.official_skill_level_score,
        calculated_at: player.official_skill_level_calculated_at,
        source_name: player.official_skill_level_source_name
      }
    end
  end
end
