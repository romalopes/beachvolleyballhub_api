# Take the account's public identity.
#
# Holds display-name, bio, visibility, and media attachments that may be
# rendered on the public profile page.  The owner may edit these fields;
# visibility controls what anonymous visitors see.
class AccountProfile < ApplicationRecord
  belongs_to :account

  # Soft visibility: public (visible to everyone, including logged-out),
  # private (visible only to the owner).  No "friends" level in v1.
  VISIBILITIES = %w[public private].freeze

  # Sections that can have independent visibility overrides.
  # Keys map to the tab keys used in the public profile UI.
  SECTION_KEYS = %i[profile player coach dashboard photos videos about].freeze
  SECTION_VISIBILITIES = %w[public private].freeze

  validates :profile_visibility, inclusion: { in: VISIBILITIES }
  validates :display_name, presence: true, if: -> { display_name.present? }
  validates :website, url: { allow_blank: true }, if: -> { website.present? }
  validates :years_experience,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 },
            allow_nil: true
  validate :section_visibility_valid_keys

  # One-attached avatar (processed via ActiveStorage; libvips may be required for variants)
  has_one_attached :avatar do |a|
    a.variant :thumb, resize: "100x100"
    a.variant :medium, resize: "400x400"
  end
  # One-attached cover image
  has_one_attached :cover_image do |a|
    a.variant :large, resize: "800x400"
  end

  # Convenience method for the public page
  def publicly_visible?
    profile_visibility == "public"
  end

  # Check whether a section is visible to the given viewer
  def section_public?(key)
    return false unless SECTION_KEYS.include?(key)
    vis = section_visibility[key.to_s]
    vis == "public" || (vis.blank? && profile_visibility == "public")
  end

  # Dashboard summary: counts of visible records grouped by kind.
  # Reuses the same visibility logic as the tab endpoints so that totals
  # never leak hidden records.
  def dashboard_summary(viewer)
    {
      player: player_portfolio(viewer).tap do |entries|
        entries.group_by(&:kind).transform_values! { |kinds| kinds.size }
      end,
      coach: coach_portfolio(viewer).tap do |entries|
        entries.group_by(&:kind).transform_values! { |kinds| kinds.size }
      end,
    }
  end

  # Player portfolio entries visible to the given viewer.
  # Returns an ActiveRecord::Relation that the caller can paginate or
  # .map(&:as_public_json) at their discretion.
  def player_portfolio(viewer)
    player_profile&.profile_history_entries
      .visible_public(viewer)
      .ordered
  end

  # Coach portfolio entries visible to the given viewer.
  def coach_portfolio(viewer)
    coach_profile&.profile_history_entries
      .visible_public(viewer)
      .ordered
  end

  # Serialization for the public API
  def as_public_json(viewer: nil)
    {
      display_name: display_name,
      bio: bio,
      nationality: nationality,
      languages: languages,
      years_experience: years_experience,
      website: website,
      profile_visibility: profile_visibility,
      avatar_url:
        avatar&.variant&.resized&.processed&.service_url("thumb"),
      cover_image_url:
        cover_image&.variant&.resized&.processed&.service_url("large"),
      section_visibility: section_visibility,
    }
  end

  private

  def section_visibility_valid_keys
    invalid_keys = section_visibility.keys - SECTION_KEYS
    return if invalid_keys.empty?
    errors.add(:section_visibility, "contains invalid section keys: #{invalid_keys.join(", ")}")
  end
end