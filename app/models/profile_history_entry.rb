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
  validates :title, presence: true
  validates :visibility, inclusion: { in: %w[public private] }
  validate :one_profile_owner

  # Scope for entries that are publicly visible on the public profile page.
  # An entry is publicly visible if:
  # - its own visibility is "public"
  # - AND the parent AccountProfile is publicly visible
  scope :visible_public, ->(viewer = nil) {
    joins(player_profile: { account: :account_profile })
      .where(visibility: "public", account_profiles: { profile_visibility: "public" })
      .or(
        joins(coach_profile: { account: :account_profile })
          .where(visibility: "public", account_profiles: { profile_visibility: "public" })
      )
  }

  # When visibility is public the entry may appear on the public profile page.
  def publicly_visible?
    visibility == "public" && (player_profile&.account_profile&.publicly_visible? ||
                               coach_profile&.account_profile&.publicly_visible?)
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
    }
  end

  private

  def one_profile_owner
    xor = (player_profile_id.present?) ^ (coach_profile_id.present?)
    errors.add(:base, "Exactly one of player_profile or coach_profile must be set") unless xor
  end
end