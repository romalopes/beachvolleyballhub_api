# Records a player's or coach's sporting history, mixing official BVBH records
# (tournament participations, training sessions, assessments) with self-reported
# entries entered by the account owner. Every item carries a provenance label so
# the public page can distinguish verified platform data from manual entries.
#
# Exactly one of player_profile_id / coach_profile_id must be present – the
# profile that "owns" this entry.  Visibility is per‑entry and follows the
# parent AccountProfile's rules.
class ProfileHistoryEntry < ApplicationRecord
  belongs_to :player_profile, optional: true
  belongs_to :coach_profile,  optional: true
  belongs_to :organisation,   optional: true

  # The type of hockey/volleyball record.
  KINDS = %w[tournament team partnership organisation achievement
             training qualification upcoming experience].freeze

  # Provenance: self‑reported is the only value in v1.  Later phases may add
  # "official" when a link workflow is approved.
  SOURCES = %w[self_reported].freeze

  validates :kind, inclusion: { in: KINDS }
  validates :source, inclusion: { in: SOURCES }
  validates :title, presence: true, length: { maximum: 200 }
  validates :visibility, inclusion: { in: %w[public private] }
  validate :one_profile_owner
  validate :ends_on_not_before_starts_on

  # Public scope used by catalogue-style queries. Portfolio endpoints apply the
  # additional role-section visibility check on AccountProfile.
  scope :visible_public, -> {
    public_accounts = AccountProfile.where(profile_visibility: "public").select(:account_id)
    public_players = PlayerProfile.where(account_id: public_accounts).select(:id)
    public_coaches = CoachProfile.where(account_id: public_accounts).select(:id)
    where(visibility: "public").where(
      "profile_history_entries.player_profile_id IN (?) OR profile_history_entries.coach_profile_id IN (?)",
      public_players, public_coaches
    )
  }

  def owner?(viewer)
    return false unless viewer&.account
    owning_profile&.account_id == viewer.account.id
  end

  def owning_profile
    player_profile || coach_profile
  end

  # When visibility is public the entry may appear only on a public role tab.
  def publicly_visible?
    return false unless visibility == "public"
    profile = owning_profile&.account&.account_profile
    return false unless profile&.publicly_visible?
    profile.section_public?(player_profile_id.present? ? :player : :coach)
  end

  def self.ordered
    order("starts_on DESC, position ASC")
  end

  # Serialization for the public API
  def as_public_json
    {
      id: id,
      kind: kind,
      source: source,
      title: title,
      partner_name: partner_name,
      result: result,
      division_label: division_label,
      starts_on: starts_on,
      ends_on: ends_on,
      position: position,
      notes: notes,
      visibility: visibility,
      player_profile_id: player_profile_id,
      coach_profile_id: coach_profile_id,
      organisation_id: organisation_id,
      profile_name: owning_profile&.display_name,
      organisation_name: organisation&.name
    }
  end

  private

  def ends_on_not_before_starts_on
    return if starts_on.blank? || ends_on.blank? || ends_on >= starts_on
    errors.add(:ends_on, "cannot be before the start date")
  end

  def one_profile_owner
    xor = (player_profile_id.present?) ^ (coach_profile_id.present?)
    errors.add(:base, "Exactly one of player_profile or coach_profile must be set") unless xor
  end
end
