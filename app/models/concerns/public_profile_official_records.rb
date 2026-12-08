# Official BVBH records merged read-only into the public portfolios.
#
# Every method here PROJECTION only: official platform data (tournament
# participations, training attendance, coaching periods, published assessment
# sessions) is never copied into profile_history_entries. Each item carries
# `source: "official"` so the UI can label provenance, and visibility follows
# the AccountProfile section rules — training history is strictly opt-in
# because the public training payload deliberately excludes the roster.
module PublicProfileOfficialRecords
  extend ActiveSupport::Concern

  private

  # --- Player portfolio: official tournaments --------------------------------

  # Tournament participations are public platform data (they already render on
  # anonymous tournament pages), so no extra opt-in is required here.
  def official_tournament_entries(_viewer, role: "player")
    return [] unless account

    TournamentParticipation.where(account_id: account.id, role: role)
                           .joins(:tournament)
                           .where(tournaments: { publication_state: %w[active archived] })
                           .includes(:tournament, participation_divisions: :tournament_division)
                           .order("tournaments.starts_at DESC")
                           .map { |p| official_tournament_entry(p) }
  end

  def official_tournament_entry(participation)
    tournament = participation.tournament
    divisions = participation.participation_divisions.filter_map(&:tournament_division)
    division_label = divisions.map { |d| d.letter_level || "Div #{d.division_number}" }
                              .join(", ").presence

    {
      id: "tournament-#{participation.id}",
      kind: "tournament",
      source: "official",
      title: tournament.name,
      role: participation.role,
      result: nil,
      division_label: division_label,
      starts_on: tournament.starts_at&.to_date,
      ends_on: tournament.ends_at&.to_date,
      position: 0,
      notes: nil,
      visibility: "public",
      organisation_id: tournament.organisation_id
    }
  end

  # --- Player portfolio: official training -----------------------------------

  # Opt-in only: the gate is an EXPLICIT `training: "public"` section override,
  # never the profile-level default, so a newly public profile does not
  # silently publish attendance history.
  def official_training_entries(_viewer)
    return [] unless account
    return [] unless section_visibility["training"] == "public"

    player_profile_ids = account.player_profiles.active.where(merged_into_profile_id: nil).select(:id)
    TrainingSessionParticipant.where(player_profile_id: player_profile_ids)
                              .joins(:training_session)
                              .where(training_sessions: { status: TrainingSession::PUBLICLY_VISIBLE_STATUSES })
                              .includes(:training_session)
                              .order("training_sessions.starts_at DESC")
                              .map { |p| official_training_entry(p) }
  end

  def official_training_entry(participant)
    session = participant.training_session

    {
      id: "training-#{participant.id}",
      kind: "training",
      source: "official",
      title: session.title,
      role: nil,
      result: nil,
      division_label: nil,
      starts_on: session.starts_at&.to_date,
      ends_on: session.ends_at&.to_date,
      position: 0,
      notes: nil,
      visibility: "public",
      status: participant.status
    }
  end

  # --- Coach portfolio: official coaching relationships ----------------------

  # One item per PlayerCoach period. The player is named ONLY when that
  # player's own AccountProfile is public; otherwise the row stays but the
  # name is withheld (an aggregate count is derivable from the row count).
  def official_coaching_relationships(_viewer)
    return [] unless account

    coach_profile_ids = account.coach_profiles.active.where(merged_into_profile_id: nil).select(:id)
    PlayerCoach.where(coach_profile_id: coach_profile_ids)
               .ordered
               .includes(player_profile: { account: :account_profile })
               .map { |period| official_coaching_relationship_entry(period) }
  end

  def official_coaching_relationship_entry(period)
    player = period.player_profile
    disclosed = player&.account&.account_profile&.publicly_visible?

    {
      id: "coaching-#{period.id}",
      kind: "experience",
      source: "official",
      title: disclosed ? "Coached #{player.full_name}" : "Coached player",
      role: "coach",
      result: nil,
      division_label: nil,
      starts_on: period.start_date,
      ends_on: period.end_date,
      position: 0,
      notes: disclosed ? nil : "Player name withheld",
      visibility: "public",
      current: period.current?,
      player_profile_id: disclosed ? period.player_profile_id : nil
    }
  end

  # --- Coach portfolio: published assessment sessions ------------------------

  # Sessions the coach published with public visibility. Draft/withdrawn and
  # non-public sessions are excluded — publishing them was already an explicit
  # author act.
  def official_coaching_sessions(_viewer)
    return [] unless account

    coach_profile_ids = account.coach_profiles.active.where(merged_into_profile_id: nil).select(:id)
    AssessmentSession.where(coach_profile_id: coach_profile_ids)
                     .where(status: "published", visibility: "public")
                     .ordered
                     .limit(50)
                     .map { |session| official_coaching_session_entry(session) }
  end

  def official_coaching_session_entry(session)
    {
      id: "assessment-session-#{session.id}",
      kind: "training",
      source: "official",
      title: session.name.presence || session.assessment_definition&.name || "Assessment session",
      role: "coach",
      result: nil,
      division_label: nil,
      starts_on: session.scheduled_on,
      ends_on: nil,
      position: 0,
      notes: nil,
      visibility: "public"
    }
  end
end
