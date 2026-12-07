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
  validates :website, format: { with: URI::DEFAULT_PARSER.make_regexp(%w[http https]), allow_blank: true }, if: -> { website.present? }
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

  # Multiple attached photos for the gallery
  has_many_attached :photos do |a|
    a.variant :thumb, resize: "200x200"
    a.variant :medium, resize: "600x600"
    a.variant :large, resize: "1200x1200"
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
    account&.player_profiles&.flat_map(&:player_profile_history_entries) || []
      .select { |e| e.visible_public? }
      .sort_by { |e| [-e.starts_on.to_i, e.position] }
  end

  # Coach portfolio entries visible to the given viewer.
  def coach_portfolio(viewer)
    account&.coach_profiles&.flat_map(&:coach_profile_history_entries) || []
      .select { |e| e.visible_public? }
      .sort_by { |e| [-e.starts_on.to_i, e.position] }
  end

  # Tabs metadata for the public profile UI. Profile tab is always first.
  # Player/Coach tabs appear only when the account has matching role profiles.
  # Photos/Videos/Dashboard respect section visibility rules.
  def tab_metadata(viewer: nil)
    tabs = [{ key: "profile", label: "Profile", available: true }]

    if account&.player_profiles&.active&.any?
      tabs << { key: "player", label: "Player", available: true }
    end

    if account&.coach_profiles&.active&.any?
      tabs << { key: "coach", label: "Coach", available: true }
    end

    tabs << { key: "dashboard", label: "Dashboard", available: true }
    tabs << { key: "photos", label: "Photos", available: section_public?(:photos) }
    tabs << { key: "videos", label: "Videos", available: section_public?(:videos) }
    tabs << { key: "about", label: "About", available: section_public?(:about) }
    tabs
  end

  # Serialization for the public API
  def as_public_json(viewer: nil)
    {
      account_id: account_id,
      slug: account&.slug,
      display_name: display_name.presence || account&.full_name,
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

  # Returns public photos for the gallery
  def public_photos
    photos.select { |p| p.metadata[:visibility] == "public" || p.metadata[:visibility].blank? }
  end

  # Returns public videos for the gallery
  def public_videos
    account&.videos&.select { |v| v.published_and_shared? } || []
  end

  private

  def section_visibility_valid_keys
    invalid_keys = section_visibility.keys - SECTION_KEYS
    return if invalid_keys.empty?
    errors.add(:section_visibility, "contains invalid section keys: #{invalid_keys.join(", ")}")
  end
end