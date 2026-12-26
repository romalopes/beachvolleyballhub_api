class AssessmentSession < ApplicationRecord
  STATUSES = %w[draft published withdrawn].freeze
  VISIBILITIES = %w[public unlisted internal private].freeze

  belongs_to :assessment_definition
  belongs_to :coach_profile
  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :group, optional: true

  has_many :participants,
           class_name: "AssessmentSessionParticipant",
           dependent: :destroy,
           inverse_of: :assessment_session
  has_many :assessments, dependent: :nullify

  has_many :consolidation_sessions,
           class_name: "RankingConsolidationSession",
           dependent: :destroy,
           inverse_of: :assessment_session

  # The club rankings that merged this session. Named for the join rather than
  # derived, so a session can always be traced back to every ranking that used it —
  # including the ones it was excluded from, which is exactly what a coach needs to
  # see when they retract a session and wonder what it affects.
  has_many :ranking_consolidations, through: :consolidation_sessions

  # Analyses that deliver this session as a deliverable (IDENTITY-265). Hired
  # analysis requests reach the session through their Analysis, never directly.
  has_many :analysis_assessment_sessions,
           dependent: :destroy,
           inverse_of: :assessment_session
  has_many :analyses, through: :analysis_assessment_sessions

  # Draft results are work in progress, not history, so deleting the session
  # takes them with it — in any status, not only while the session itself is a
  # draft. A published or withdrawn session that is hard-deleted can never be
  # republished, so its unsent rows would otherwise float in the catalogue
  # attached to no session at all: the orphaned drafts that used to block the
  # players' profile deletion forever. Rated results are history, so the
  # `dependent: :nullify` below keeps every active or withdrawn row alive with
  # a null session (pinned by assessment_session_test.rb).
  #
  # `prepend: true` is required, not cosmetic. `dependent: :nullify` registers
  # its own before_destroy earlier, and by the time an ordinary callback runs
  # the session ids are already gone, so the rows this must remove can no
  # longer be identified as belonging to this session. Prepending runs first.
  #
  # A published session is archival, so `dependent: :nullify` governs the
  # assessments in that case: the result survives with a null session, which
  # assessment_session_test.rb pins.
  before_destroy :discard_own_draft_results, prepend: true

  # Admins may hard-delete a published session, and a consolidation that sourced
  # it must not be destroyed along with it. The restrictive foreign key would
  # otherwise raise. A published consolidation is unaffected — its rows and
  # snapshot are self-contained frozen data (D24) — while a draft one now rests
  # on fewer sessions, so it is told why.
  before_destroy :detach_from_consolidations, prepend: true

  # Visibility & sharing
  before_validation :ensure_public_slug, on: :create
  before_validation :ensure_visibility_default
  # Clear share token when leaving unlisted
  before_save :clear_share_token_if_not_unlisted, if: :visibility_changed?

  validates :status, inclusion: { in: STATUSES }
  validates :visibility, inclusion: { in: VISIBILITIES }
  validates :public_slug, presence: true, uniqueness: true
  validates :share_token_digest, uniqueness: true, allow_nil: true
  validates :assessment_definition, :coach_profile, presence: true
  validate :definition_must_be_active, on: :create
  validate :published_at_must_be_present, if: :published?

  scope :ordered, -> { order(scheduled_on: :desc, created_at: :desc) }
  scope :visible_to_public, -> { where(visibility: "public") }
  scope :visible_to_internal, -> { where(visibility: %w[public internal]) }
  scope :unlisted, -> { where(visibility: "unlisted") }
  # --- skill level calculation eligibility (IDENTITY-270, V4 §4.1, §6.1) ---
  # A source must be both `eligible_for_skill_level_calculation` AND `published`
  # to appear in the skill-level source selection UI.
  # Default false: enabling eligibility is an explicit author act; backfill to true
  # would silently turn every historical session into a calculation source.
  # Only the author (coach of record) or a curator/admin may toggle this flag
  # on a published source (see assessment_sessions_controller.rb exception).
  scope :skill_level_eligible, -> { where(eligible_for_skill_level_calculation: true) }

  def draft?
    status == "draft"
  end

  def published?
    status == "published"
  end

  def withdrawn?
    status == "withdrawn"
  end

  def public?
    visibility == "public"
  end

  def unlisted?
    visibility == "unlisted"
  end

  def internal?
    visibility == "internal"
  end

  def private?
    visibility == "private"
  end

  # A withdrawal is a retraction, so it is only reachable from published: a draft
  # is discarded by deleting it, and a withdrawn session is already retracted.
  def withdrawable?
    published?
  end

  # Only an admin restores a withdrawn session, and the destination is chosen by
  # the caller. Returning to `published` is NOT a plain status write — it must go
  # through AssessmentSessionPublisher so the session's assessments are activated
  # again. Flipping the column alone would leave a published session whose results
  # are still drafts, and a ranking built on it would score nothing.
  def restorable?
    withdrawn?
  end

  def included_participants
    participants.included
  end

  # ---- Share token handling -------------------------------------------------

  # Generate a new share token, store its SHA-256 digest, return the raw token once.
  # Caller must persist the record. Atomic replacement: invalidates any previous token.
  def regenerate_share_token!
    raw_token = SecureRandom.urlsafe_base64(24)
    self.share_token_digest = Digest::SHA256.hexdigest(raw_token)
    raw_token
  end

  # Clear the share token (used when visibility leaves unlisted).
  def clear_share_token!
    self.share_token_digest = nil
  end

  # Verify a raw token against the stored digest.
  def valid_share_token?(raw_token)
    return false if share_token_digest.blank?
    Digest::SHA256.hexdigest(raw_token) == share_token_digest
  end

  # Class method: find unlisted session by raw token (constant-time digest compare).
  def self.find_by_share_token!(raw_token)
    digest = Digest::SHA256.hexdigest(raw_token)
    find_by!(share_token_digest: digest, visibility: "unlisted")
  end

  private

  # Ensure visibility defaults to 'internal' at model level (DB also has default).
  def ensure_visibility_default
    self.visibility ||= "internal"
  end

  # Generate a stable, human-readable slug from the name with a random suffix.
  # Kept stable after creation — does NOT change when name changes.
  def ensure_public_slug
    return if public_slug.present?
    generate_unique_public_slug
  end

  def generate_unique_public_slug
    base = name.presence || "assessment"
    # parameterize: lowercase, alphanumeric + hyphens, no leading/trailing hyphens
    base_slug = base.parameterize
    base_slug = "assessment" if base_slug.blank?

    loop do
      suffix = SecureRandom.urlsafe_base64(6).tr("_-", "ab") # 6 chars, url-safe
      candidate = "#{base_slug}-#{suffix}"
      break self.public_slug = candidate unless self.class.exists?(public_slug: candidate)
    end
  end

  # Called before_save when visibility changes: clear token if no longer unlisted.
  def clear_share_token_if_not_unlisted
    return if unlisted?
    self.share_token_digest = nil
  end

  # Every draft row this session carried, its per-discipline inputs included.
  # The discard is delegated to Assessment.discard_drafts so the session path
  # and the profile-deletion path cannot drift apart — and so the restrictive
  # category-score association can never silently abort a row's destroy again.
  def discard_own_draft_results
    Assessment.discard_drafts(assessments)
  end

  # Removing this session must leave every consolidation that referenced it
  # standing, with the reason recorded rather than silently swallowed.
  #
  # A published consolidation keeps its frozen rows and snapshots untouched — the
  # session was only ever a pointer to them, and that is the whole point of D24.
  # A draft consolidation, though, re-derives from its sources at publish time,
  # so a detached source silently changes the ranking it would produce. This
  # `source_warnings` entry is the only record that it now rests on fewer
  # sessions than were originally chosen; a published one is never rewritten.
  def detach_from_consolidations
    consolidation_sessions.includes(:ranking_consolidation).each do |join|
      consolidation = join.ranking_consolidation
      next if consolidation.nil? || consolidation.published?

      consolidation.update!(
        source_warnings: consolidation.source_warnings + [ {
          assessment_session_id: id,
          name: name,
          incomplete_count: 0,
          incomplete_players: [],
          reason: "source_session_deleted"
        } ]
      )
    end
  end

  def definition_must_be_active
    return if assessment_definition&.status == "active"

    errors.add(:assessment_definition, "must be active")
  end

  def published_at_must_be_present
    errors.add(:published_at, "must be present when publishing") if published_at.blank?
  end
end
