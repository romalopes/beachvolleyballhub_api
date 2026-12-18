# Player-specific characteristics of an Account.
#
# This is a domain descriptor, not an authorization role and not an
# authentication record: contact and credential data live on Account.
class PlayerProfile < ApplicationRecord
  include Sluggable
  include ProfileArchiveLifecycle

  STATUSES = %w[active archived].freeze

  # Preferred court side. `any_side` covers players happy to play either.
  PREFERRED_POSITIONS = %w[left right any_side].freeze
  PREFERRED_POSITION_LABELS = {
    "left" => "Left",
    "right" => "Right",
    "any_side" => "Any side",
  }.freeze

  # Preferred on-court function: defence, blocking, or a split role.
  PREFERRED_FUNCTIONS = %w[defender full_time_defender blocker full_time_blocker split].freeze
  PREFERRED_FUNCTION_LABELS = {
    "defender" => "Defender",
    "full_time_defender" => "Full time defender",
    "blocker" => "Blocker",
    "full_time_blocker" => "Full time blocker",
    "split" => "Split",
  }.freeze

  # Self-reported skill level. Deliberately reuses the official letter scale
  # (B..AAAA, see SkillLevelFromScore) so self-reported and official levels
  # share one vocabulary.
  SELF_REPORTED_LEVELS = SkillLevelCalculator::SkillLevelFromScore.all_levels.freeze

  # Visibility dimension (soft variant, same vocabulary as TrainingSession):
  #   * shared  — the normal case: every training manager sees the player in
  #     the catalogue;
  #   * private — hidden from other coaches' lists and detail, so a coach can
  #     keep a player to themselves. Curators and admins still see everything,
  #     and the flag never blocks scheduling: any coach can add any player to
  #     any session. Soft means *presentation*, not authorization — the only
  #     hard ownership rule is that the visibility switch itself may be flipped
  #     only by the owner or an admin.
  VISIBILITIES = %w[shared private].freeze

  # `created_by` is the owner recorded at creation: the FK is stamped from the
  # authenticated request (see the create actions), and never accepted from
  # the client — mass-assignment from `player_params`/`coach_params` does not
  # include it, so neither create nor update can set it from the payload.
  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :created_by_account, class_name: "Account", optional: true
  # A staff-recorded player can exist before an Account is linked or claimed.
  belongs_to :account, optional: true
  belongs_to :merged_into_profile, class_name: "PlayerProfile", optional: true

  # Returns the canonical (merged-to) profile, or the profile itself if not merged
  def canonical_profile
    merged_into_profile || self
  end

  # Returns the canonical (merged-to) profile, or the profile itself if not merged
  def canonical_profile
    merged_into_profile || self
  end
  belongs_to :merged_by_account, class_name: "Account", optional: true
  has_many :merged_profiles, class_name: "PlayerProfile", foreign_key: :merged_into_profile_id, dependent: :restrict_with_error
  has_many :claim_invitations, as: :claimable, dependent: :restrict_with_error
  has_many :organisation_memberships, as: :memberable, dependent: :restrict_with_error

  has_many :training_session_participants, dependent: :restrict_with_error, inverse_of: :player_profile
  has_many :assessment_session_participants, dependent: :restrict_with_error, inverse_of: :player_profile
  # Hired analyses requested by this player (IDENTITY-265); requests carry the
  # profile so the produced Analysis can list the player as a participant.
  has_many :analysis_requests, dependent: :nullify
  has_many :ranking_consolidation_rows, dependent: :restrict_with_error
  has_many :player_claims, dependent: :restrict_with_error

  has_many :player_profile_history_entries, class_name: "ProfileHistoryEntry", dependent: :destroy, foreign_key: :player_profile_id
  has_many :coach_profile_history_entries, class_name: "ProfileHistoryEntry", dependent: :destroy, foreign_key: :coach_profile_id

  has_many :groups, through: :account

  # Assessments are the player's coaching history, so a profile may never be
  # destroyed while they exist: the row is the evidence a coach recorded, and
  # history that can vanish is history nobody can trust. Profiles leave the
  # catalogue by becoming `archived` instead of being deleted (see the
  # archive-not-delete rule), so this only guards a mistake.
  has_many :assessments, dependent: :restrict_with_error

  # Who coaches this player, and who has coached them before. The join is a
  # period (see PlayerCoach), and `restrict_with_error` rather than `:destroy` for
  # the same reason assessments use it: a period of coaching is history somebody
  # else may depend on. A profile leaves the catalogue by becoming `archived`.
  has_many :player_coaches, dependent: :restrict_with_error
  has_many :coaches, through: :player_coaches, source: :coach_profile

  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :visibility, presence: true, inclusion: { in: VISIBILITIES }
  validates :preferred_position, inclusion: { in: PREFERRED_POSITIONS }, allow_nil: true
  validates :preferred_function, inclusion: { in: PREFERRED_FUNCTIONS }, allow_nil: true
  validates :self_reported_level, inclusion: { in: SELF_REPORTED_LEVELS }, allow_nil: true
  validates :official_skill_level, inclusion: { in: SkillLevelCalculator::SkillLevelFromScore.all_levels }, allow_nil: true
  validates :official_skill_level_score, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }, allow_nil: true
  validates :official_skill_level_source_type, inclusion: { in: %w[AssessmentSession RankingConsolidation] }, allow_nil: true
  validates :official_skill_level_source_id, presence: true, if: -> { official_skill_level.present? }
  validates :official_skill_level_calculated_at, presence: true, if: -> { official_skill_level.present? }
  validates :official_skill_level_source_id, presence: true, if: -> { official_skill_level_source_type.present? }
  validates :official_skill_level_source_type, presence: true, if: -> { official_skill_level_source_id.present? }

  before_validation :ensure_display_name
  validates :display_name, presence: true
  validate :merge_state_is_consistent

  scope :active, -> { where(status: "active") }

# Returns the "primary" profile per account for search dedup:
# - One row per account_id among active profiles, latest updated_at DESC, id DESC tiebreak
# - Plus all unlinked profiles (account_id: nil), which always pass through
  # Returns the "primary" profile per account for search dedup.
  # Implemented as a class method that returns ActiveRecord relations combined.
  # The actual dedup logic is applied in the controller/index actions.
  # This scope returns all active profiles plus unlinked profiles,
  # and the caller is responsible for deduping one per account.
  # 
  # Soft visibility for the catalogue: a training manager sees the shared
  # profiles plus the private ones they recorded themselves. This is the
  # project's first ownership boundary, deliberately overriding the sessions'
  # "role-based only" convention: a session created yesterday by one coach
  # must stay manageable by the others, but a player a coach keeps private
  # must not appear in another coach's list.
  scope :visible_to, ->(user) {
    return all if user.nil?
    return all if user.admin? || user.curator?

    base = where(visibility: "shared").or(ProfileOwnership.account_scope(all, user))
    # §15: belonging to the same club as a player is itself a reason to see them.
    # This is what a membership is *for* — otherwise a club's roster would have to
    # be restated as a list of coach-player grants and would drift out of date.
    account = user.account
    return base unless account

    organisation_ids = OrganisationMembership.active.where(account_id: account.id).pluck(:organisation_id)
    return base if organisation_ids.empty?

    peer_account_ids = OrganisationMembership.active.where(organisation_id: organisation_ids).where.not(account_id: nil).select(:account_id)
    base.or(where(account_id: peer_account_ids))
  }
  scope :owned_by, ->(user) { ProfileOwnership.account_scope(all, user) }

  def shared?
    visibility == "shared"
  end

  def private?
    visibility == "private"
  end

  # Single source of truth for "may this user see this profile?" — the
  # catalogue, the detail endpoints and any future caller must use this
  # instead of reimplementing the rules.
  def visible_to_user?(user)
    ProfilePolicy.new(actor: user, profile: self).view?
  end

  def owner?(user)
    ProfileOwnership.owned_by?(self, user)
  end

  # Only the owner or an admin may flip the visibility switch.
  def visibility_change_permitted?(user)
    user.present? && (user.admin? || owner?(user))
  end

  def full_name = display_name.presence || account&.full_name

  # Returns the human-readable name of the official skill level source.
  # Returns nil if no source is set.
  def official_skill_level_source_name
    return nil unless official_skill_level_source_type.present? && official_skill_level_source_id.present?

    case official_skill_level_source_type
    when "AssessmentSession"
      AssessmentSession.find_by(id: official_skill_level_source_id)&.name
    when "RankingConsolidation"
      RankingConsolidation.find_by(id: official_skill_level_source_id)&.name
    end
  end

  source_column :display_name

  def merged?
    merged_into_profile_id.present?
  end

  def canonical_profile
    merged? ? merged_into_profile&.canonical_profile || merged_into_profile : self
  end

  def account_status = account_id.present? ? "connected" : "profile_only"

  # Marks whether this profile is the "primary" one for its account in search results.
  # Explicit `is_primary` flag takes precedence; falls back to derived rule
  # (latest updated_at, id DESC tiebreak among active profiles with same account_id).
  # Unlinked profiles (account_id nil) always pass through and are considered primary.
  def primary?
    return true if account_id.nil?
    return true if is_primary

    # Derived: latest active profile per account
    self.class.where(account_id:, status: "active")
      .order("updated_at DESC, id DESC")
      .first&.id == id
  end

  # Explicitly marks this profile as primary for its account.
  # Sets is_primary = true on this profile and false on all other profiles
  # belonging to the same account.
  def set_as_primary!
    transaction do
      self.class.where(account_id:).update_all(is_primary: false)
      update!(is_primary: true)
    end
  end

  # API-facing alias: callers address a profile by `<resource>_profile_id`
  # (training session participants already use that shape), so payloads carry
  # both the generic `id` and this domain-specific key.
  def player_profile_id
    id
  end

  # Number of training sessions this player has been invited to. Part of the
  # player-detail payload (training history); callers should eager load
  # training_session_participants to avoid an extra query.
  def training_session_count
    training_session_participants.size
  end

  # Published coaching history only: `assessment_count` and the `assessments`
  # slice on GET /players/:id count what every training manager may see.
  # Drafts and withdrawn rows are someone's working notes, not club knowledge,
  # and they leave these counters alone. Callers who feed them into a user
  # payload should still apply `visible_to(user)` first — the public status
  # is necessary but not sufficient, because the assessed player may be
  # private to the caller.
  def active_assessment_count
    assessments.active.count
  end

  # Latest published rating per rubric, newest first. "Per rubric" means the
  # discipline's id, or — when the rubric is free text — the text itself, so two
  # `custom_discipline` rows never collapse into one entry. Only one assessment
  # runs at a time here (the SPA renders a handful of rows), so the grouping
  # stays in Ruby where the reader can see it.
  def latest_rated_assessments
    assessments.active.ordered.includes(:discipline, :created_by, :coach_profile).group_by(&:rubric_key).map do |_, rows|
      rows.max_by(&:created_at)
    end.sort_by(&:created_at).reverse
  end

  private

  def ensure_display_name
    return if display_name.present?

    self.display_name = account&.full_name.presence
  end

  def merge_state_is_consistent
    errors.add(:merged_into_profile, "cannot be this profile") if merged_into_profile_id.present? && merged_into_profile_id == id
    if merged_into_profile_id.present? && (status != "archived" || merged_at.nil? || archived_at.nil? || merged_by_account_id.nil?)
      errors.add(:merged_into_profile, "requires archived status, timestamps, and a merging account")
    end
  end

  def metadata
    {
      id: id,
      player_profile_id: player_profile_id,
      preferred_position: preferred_position,
      preferred_function: preferred_function,
      self_reported_level: self_reported_level,
      status: status,
      visibility: visibility,
      created_by: created_by ? { id: created_by.id, name: created_by.name } : nil,
      full_name: full_name,
      account_status: account_status,

      created_at: created_at,
      updated_at: updated_at
    }
  end
end
