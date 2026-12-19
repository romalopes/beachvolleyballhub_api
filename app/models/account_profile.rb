# Take the account's public identity.
#
# Holds display-name, bio, visibility, and media attachments that may be
# rendered on the public profile page.  The owner may edit these fields;
# visibility controls what anonymous visitors see.
class AccountProfile < ApplicationRecord
  include PublicProfileOfficialRecords

  belongs_to :account
  # Nationality as a Country association (FK: nationality_id)
  # The string column `nationality` is retained for backward compatibility
  belongs_to :nationality_country, class_name: "Country", foreign_key: :nationality_id, optional: true

  # Soft visibility: public (visible to everyone, including logged-out),
  # private (visible only to the owner).  No "friends" level in v1.
  VISIBILITIES = %w[public private].freeze

  # Sections that can have independent visibility overrides.
  # Keys map to the tab keys used in the public profile UI.
  SECTION_KEYS = %i[profile player coach dashboard photos videos about training].freeze
  SECTION_VISIBILITIES = %w[public private].freeze

  # Social platforms supported on the public profile. Keys are used as the
  # jsonb keys on `social_links` and as labels in the edit form.
  SOCIAL_PLATFORMS = %w[instagram tiktok youtube facebook].freeze

  validates :profile_visibility, inclusion: { in: VISIBILITIES }
  validates :display_name, presence: true, if: -> { display_name.present? }
  validates :website, format: { with: URI::DEFAULT_PARSER.make_regexp(%w[http https]), allow_blank: true }, if: -> { website.present? }
  validates :years_experience,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 },
            allow_nil: true
  validate :section_visibility_valid_keys
  validate :social_links_valid_urls
  validate :profile_images_are_valid

  # One-attached avatar (processed via ActiveStorage; libvips may be required for variants)
  has_one_attached :avatar do |a|
    a.variant :thumb, resize: "100x100"
    a.variant :medium, resize: "400x400"
  end
  # One-attached cover image
  has_one_attached :cover_image do |a|
    a.variant :large, resize: "800x400"
  end

  has_many :profile_photos, dependent: :destroy
  has_many :video_references, as: :referenced, dependent: :destroy
  has_many :profile_videos, through: :video_references, source: :video

  validates :display_name, length: { maximum: 120 }, allow_blank: true
  validates :bio, length: { maximum: 5_000 }, allow_blank: true
  validates :nationality, :languages, length: { maximum: 200 }, allow_blank: true

  # Convenience method for the public page
  def publicly_visible?
    profile_visibility == "public"
  end

  def owner?(viewer)
    viewer.present? && viewer.account&.id == account_id
  end

  def manager?(viewer)
    owner?(viewer) || viewer&.admin? || viewer&.curator? || false
  end

  # Whether a section may be rendered for this viewer. Private profiles are
  # visible to their owner/managers, while anonymous visitors require both a
  # public profile and a public section override/default.
  def section_visible?(key, viewer: nil)
    return true if manager?(viewer)
    publicly_visible? && section_public?(key)
  end

  # Check whether a section is public independently of the current viewer.
  def section_public?(key)
    key = key.to_sym
    return false unless SECTION_KEYS.include?(key)
    visibility = section_visibility[key.to_s]
    visibility == "public" || (visibility.blank? && publicly_visible?)
  end

  def dashboard_summary(viewer = nil)
    PublicProfileDashboard.new(profile: self, viewer: viewer).call
  end

  # Public/owner-visible player history. Official records are read-only
  # projections; manual entries remain self-reported and are never duplicated.
  def player_portfolio(viewer = nil)
    return [] unless account && section_visible?(:player, viewer: viewer)

    manual = history_entries(:player, viewer).map(&:as_public_json)
    official = official_tournament_entries(viewer, role: "player") +
               official_training_entries(viewer)
    sort_portfolio(manual + official)
  end

  # Public/owner-visible coaching history. Player names in official coaching
  # relationships are disclosed only by the coached player's own public profile.
  def coach_portfolio(viewer = nil)
    return [] unless account && section_visible?(:coach, viewer: viewer)

    manual = history_entries(:coach, viewer).map(&:as_public_json)
    official = official_tournament_entries(viewer, role: "coach") +
               official_coaching_relationships(viewer) +
               official_coaching_sessions(viewer)
    sort_portfolio(manual + official)
  end
  # Tabs are derived from actual role profiles and section visibility. Profile
  # is always first; no empty role selector or unavailable public tab is exposed.
  def tab_metadata(viewer: nil)
    tabs = [ { key: "profile", label: "Profile", available: true } ]
    tabs << { key: "player", label: "Player", available: true } if role_profiles(:player).exists? && section_visible?(:player, viewer: viewer)
    tabs << { key: "coach", label: "Coach", available: true } if role_profiles(:coach).exists? && section_visible?(:coach, viewer: viewer)
    tabs << { key: "dashboard", label: "Dashboard", available: true } if section_visible?(:dashboard, viewer: viewer)
    %i[photos videos about].each do |key|
      tabs << { key: key.to_s, label: key.to_s.capitalize, available: true } if section_visible?(key, viewer: viewer)
    end
    tabs
  end

  # Public DTO. Contact details, addresses, private/friends locations, private
  # section settings, and role-catalogue visibility values are never serialized.
  def as_public_json(viewer: nil)
    payload = {
      account_id: account_id,
      slug: account&.slug,
      display_name: display_name.presence || account&.full_name,
      avatar_url: profile_image_endpoint(:avatar, viewer),
      cover_image_url: profile_image_endpoint(:cover_image, viewer)
    }

    if section_visible?(:profile, viewer: viewer)
      nationality_payload = if nationality_country.present?
                              { code: nationality_country.code, name: nationality_country.name, flag_emoji: nationality_country.flag_emoji }
                            elsif read_attribute(:nationality).present?
                              read_attribute(:nationality) # fallback to string for backward compat
                            end
      payload.merge!(bio: bio, nationality: nationality_payload, languages: languages,
                     years_experience: years_experience, website: website,
                     social_links: social_links)
    end
    if section_visible?(:player, viewer: viewer)
      payload[:player_profiles] = role_profiles(:player).select(&:primary?).map { |profile| role_profile_json(profile) }
    end
    if section_visible?(:coach, viewer: viewer)
      payload[:coach_profiles] = role_profiles(:coach).select(&:primary?).map { |profile| role_profile_json(profile) }
    end
    if section_visible?(:about, viewer: viewer) || section_visible?(:profile, viewer: viewer)
      payload[:locations] = public_locations
    end
    if manager?(viewer)
      payload[:profile_visibility] = profile_visibility
      payload[:section_visibility] = section_visibility
    end
    payload
  end

  # Only active, explicitly public AccountLocations are returned. The existing
  # `friends` value is intentionally excluded until a social graph exists.
  def public_locations
    return [] unless account

    account.account_locations.publicly_visible.includes(:location).ordered.map do |account_location|
      location = account_location.location
      {
        id: account_location.id,
        role: account_location.role,
        visibility: "public",
        location: {
          id: location.id,
          name: location.name,
          slug: location.slug,
          location_type: location.location_type,
          locality: location.locality,
          administrative_area: location.administrative_area,
          country_code: location.country_code
        }
      }
    end
  end

  def public_photos(viewer = nil)
    return ProfilePhoto.none unless section_visible?(:photos, viewer: viewer)

    photos = profile_photos.ordered.includes(image_attachment: :blob)
    manager?(viewer) ? photos : photos.visible_public
  end

  def public_videos(viewer = nil)
    return [] unless section_visible?(:videos, viewer: viewer)

    references = video_references.order(:position, :id).includes(:video)
    references = references.select { |reference| reference.video.published_and_shared? } unless manager?(viewer)
    references
  end

  def profile_image_endpoint(kind, viewer)
    attachment = public_send(kind)
    return nil unless attachment.attached?
    return nil unless publicly_visible? || manager?(viewer)

    identifier = account.slug.presence || account.id
    "/profiles/#{identifier}/#{kind}"
  end

  private

  def history_entries(role, viewer)
    relation = if role == :player
      ProfileHistoryEntry.where(player_profile_id: role_profiles(role).select(:id))
                         .includes(:player_profile, :organisation)
    else
      ProfileHistoryEntry.where(coach_profile_id: role_profiles(role).select(:id))
                         .includes(:coach_profile, :organisation)
    end
    relation = relation.where(visibility: "public") unless manager?(viewer)
    relation.ordered.to_a
  end

  def sort_portfolio(entries)
    entries.sort_by { |entry| [ -portfolio_timestamp(entry[:starts_on]), entry[:position].to_i ] }
  end

  def portfolio_timestamp(value)
    return 0 if value.blank?
    return value.to_time.to_i if value.respond_to?(:to_time)
    Date.iso8601(value.to_s).to_time.to_i
  rescue ArgumentError
    0
  end

  def role_profiles(role)
    return PlayerProfile.none unless account

    profiles = role == :player ? account.player_profiles : account.coach_profiles
    profiles.active.where(merged_into_profile_id: nil)
  end

  def role_profile_json(profile)
    base = {
      id: profile.id,
      slug: profile.slug,
      display_name: profile.display_name,
      is_primary: profile.respond_to?(:is_primary) ? profile.is_primary : nil
    }

    case profile
    when PlayerProfile
      base.merge(
        preferred_position: profile.preferred_position,
        preferred_function: profile.preferred_function,
        self_reported_level: profile.self_reported_level,
        official_skill_level: profile.official_skill_level,
        official_skill_level_score: profile.official_skill_level_score
      )
    when CoachProfile
      base.merge(
        coaching_level: profile.coaching_level,
        qualifications: profile.qualifications
      )
    else
      base
    end
  end

  def section_visibility_valid_keys
    values = section_visibility.to_h
    invalid_keys = values.keys.map(&:to_s) - SECTION_KEYS.map(&:to_s)
    errors.add(:section_visibility, "contains invalid section keys: #{invalid_keys.join(", ")}") if invalid_keys.any?
    invalid_values = values.values.map(&:to_s) - SECTION_VISIBILITIES
    if invalid_values.any?
      errors.add(:section_visibility, "accepts only public or private; friends locations are not public-profile visible")
    end
  end

  def social_links_valid_urls
    return if social_links.blank?

    social_links.each do |platform, url|
      next if url.blank?

      unless SOCIAL_PLATFORMS.include?(platform)
        errors.add(:social_links, "#{platform} is not a supported platform")
        next
      end

      begin
        uri = URI.parse(url)
        unless uri.is_a?(URI::HTTP) || uri.is_a?(URI::HTTPS)
          errors.add(:social_links, "#{platform} must be a valid http/https URL")
        end
      rescue URI::InvalidURIError
        errors.add(:social_links, "#{platform} must be a valid URL")
      end
    end
  end

  private

  def profile_images_are_valid
    { avatar: avatar, cover_image: cover_image }.each do |name, attachment|
      next unless attachment.attached?
      errors.add(name, "must be a JPEG, PNG, or WebP image") unless ProfilePhoto::CONTENT_TYPES.include?(attachment.blob.content_type)
      errors.add(name, "must be smaller than 10 MB") if attachment.blob.byte_size > ProfilePhoto::MAX_IMAGE_SIZE
    end
  end
end
