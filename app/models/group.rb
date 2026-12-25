# A named set of players a session can be run against — "U19 squad", "Monday
# group".
#
# A group is a *selection aid*, not an authorization boundary. It exists so a
# coach picking participants for an assessment session does not re-search twenty
# accounts every time; membership confers no access of its own. What it does carry
# is ownership and a leaving date, because plan §2.6 gives ownership exactly one
# source of truth and §2.5 requires memberships to be ended rather than removed.
# Those are facts about the roster, not about access.
#
# Archive-not-delete: a group that has been used to run sessions is history, so
# it becomes `archived` rather than disappearing from under the sessions that
# named it.
class Group < ApplicationRecord
  include Sluggable
  source_column :name

  STATUSES = %w[active archived].freeze

  # Same vocabulary and same reasoning as PlayerProfile: `shared` is the normal
  # case, `private` keeps a group to its creator while curators and admins still
  # see everything. Soft means *presentation*, never authorization.
  VISIBILITIES = %w[shared private].freeze

  # Audit only: who recorded the row. Never consulted for authority — `owner?`
  # reads the membership instead (§2.6). Note visibility still legitimately keys
  # off this, because "private to its creator" is a presentation rule rather than
  # a statement about who may run the group.
  belongs_to :created_by, class_name: "User", optional: true

  # Membership is on Account, so the roster may hold a staff-recorded unclaimed
  # account; the organisation is the one that makes "these members share
  # something" checkable.
  # Optional: see the migration — no existing group had one and none can be
  # inferred, so requiring it here would refuse every pre-existing row.
  belongs_to :organisation, optional: true
  belongs_to :default_location, class_name: "Location", optional: true

  # Membership rows only describe the roster; removing the group removes the
  # roster, which is not history in the way a session is.
  has_many :group_memberships, dependent: :destroy, inverse_of: :group
  has_many :accounts, through: :group_memberships

  # Owner-published announcements (IDENTITY-291). Stored once against the group;
  # recipients are derived from current membership at fan-out time.
  has_many :group_announcements, dependent: :destroy

  # Weekly Playing Availability Timetables owned by this group (IDENTITY-293).
  # Feature content, not roster history: destroyed with the group, unlike
  # memberships which are ended rather than removed.
  has_many :playing_schedules, dependent: :destroy

  # A group that has run sessions is history; deleting it is restricted so it
  # must be archived instead of leaving orphaned references.
  has_many :assessment_sessions, dependent: :restrict_with_error

  normalizes :name, with: ->(value) { value.strip.presence }

  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :visibility, presence: true, inclusion: { in: VISIBILITIES }
  validate :default_location_is_selectable
  validate :default_location_belongs_to_organisation

  # The decision recorded in plan §10 — a group is members who *share* an
  # Organisation — is only enforceable now that the organisation is stored. Checked
  # when it is set or changed, so re-pointing a group at an organisation whose
  # members it does not actually contain is refused at the source rather than left
  # to drift. Adding a later member goes through the same rule via
  # `#shares_organisation?`.
  validate :members_share_the_organisation,
           if: -> { organisation_id.present? && (new_record? || will_save_change_to_organisation_id?) }

  # Does every one of these subjects belong to the group's organisation?
  # Vacuously true when there is no organisation: the rule has nothing to check
  # against, and refusing would invent a constraint nobody asked for.
  #
  # `organisation` is overridable so a caller can ask about the state a request
  # *would* produce — a group being moved and re-rostered in one call has to be
  # checked against its new organisation.
  #
  # Subjects may be Accounts (`account_ids:`) or polymorphic memberables
  # (`memberables:`) — a profile-keyed member counts as sharing the organisation
  # when it is itself an active member of it, mirroring how an accountless
  # profile joins a group in its own right (§4.4).
  def shares_organisation?(_person_ids = [], organisation = organisation_id, account_ids: [], memberables: [])
    return true if organisation.blank?

    memberables = Array(memberables).compact
    account_ids = Array(account_ids).compact.map(&:to_i).uniq
    return true if account_ids.empty? && memberables.empty?

    memberables.all? { |memberable| subject_is_org_member?(memberable, organisation) } &&
      (account_ids.empty? || org_member_account_ids(organisation, account_ids).size == account_ids.size)
  end

  scope :active, -> { where(status: "active") }
  scope :ordered, -> { order(:name, :id) }
  # Ownership is a membership, so "mine" is a join rather than a column match.
  # `none` rather than an unfiltered `all` when the caller has no Account, which
  # would otherwise return every group to an accountless user.
  scope :owned_by, ->(user) {
    account_id = user&.account&.id
    if account_id.nil?
      none
    else
      joins(:group_memberships)
        .where(group_memberships: { role: "owner", status: "active", account_id: account_id })
        .distinct
    end
  }

  # The catalogue lists active groups; a private group is visible to the person
  # who recorded it, and curators/admins see everything — the same pair
  # PlayerProfile#visible_to treats as unlimited.
  scope :visible_to, ->(user) {
    return all if user.nil?
    return all if user.admin? || user.curator?

    where(visibility: "shared").or(where(created_by_id: user.id))
  }

  def visible_to_user?(user)
    return true if shared?
    return true if user.nil?
    return true if user.admin? || user.curator?
    return true if user.account && group_memberships.active.exists?(account_id: user.account.id)

    created_by_id.present? && created_by_id == user.id
  end

  # The single source of truth for who runs this group (§2.6). Reads the active
  # owner membership rather than `created_by_id`, so a group handed to somebody
  # else is manageable by its new owner and by nobody else.
  def owner?(user)
    account_id = user&.account&.id
    return false if account_id.nil?

    group_memberships.owners.exists?(account_id: account_id)
  end

  # The active owner membership, or nil. Callers that render who owns a group
  # should use this rather than re-deriving it.
  def owner_membership
    group_memberships.owners.includes(:account).first
  end

  def archived?
    status == "archived"
  end

  def shared?
    visibility == "shared"
  end

  def private?
    visibility == "private"
  end

  def status_label
    status.to_s.capitalize
  end

  # Join policy selected from /identity self-service: when true, a join request
  # creates a `pending` membership for review instead of an active row. Open
  # (false) preserves the current direct-join behaviour. Archived groups never
  # accept joins either way.
  def approval_required?
    requires_approval?
  end

  # Who may approve a pending join request: the group's active owner, the
  # active owner/administrators of its organisation (when it has one), plus
  # site oversight (curator/admin).
  def approvable_by?(member)
    account_id = member.is_a?(Account) ? member.id : member&.account&.id
    return true if member.respond_to?(:admin?) && member.admin?
    return true if member.respond_to?(:curator?) && member.curator?
    return false if account_id.nil?

    return true if group_memberships.owners.exists?(account_id: account_id)

    organisation.present? &&
      organisation.organisation_memberships.active.manageable.where(account_id: account_id).exists?
  end

  # Active members, not rows. An ended membership is history about the squad and
  # must not be counted as somebody currently in it.
  def player_count
    group_memberships.active.size
  end

  def manageable_by?(user)
    user.present? && (user.admin? || user.curator? || owner?(user))
  end

  alias_method :deletable_by?, :manageable_by?

  def metadata
    {
      id: id,
      name: name,
      slug: slug,
      description: description,
      visibility: visibility,
      status: status,
      status_label: status_label,
      requires_approval: requires_approval,
      approval_required: approval_required?,
      can_edit: manageable_by?(Current&.user),
      can_archive: manageable_by?(Current&.user),
      can_delete: deletable_by?(Current&.user),
      can_approve_members: approvable_by?(Current&.user),
      my_membership: current_user_membership,
      player_count: player_count,
      # Who runs it, from the membership rather than from `created_by`, so this
      # cannot drift from what `owner?` decides.
      owner: owner_membership&.then do |membership|
        { id: membership.account_id, account_id: membership.account_id,
          name: membership.player_name }
      end,
      # Present but null for a group placed before this column existed.
      organisation: organisation && {
        id: organisation.id,
        name: organisation.name,
        slug: organisation.slug
      },
      default_location: default_location&.summary,
      effective_default_location: effective_default_location&.summary,
      # Audit only — deliberately not named "owner".
      created_by: created_by ? { id: created_by.id, name: created_by.name } : nil,
      created_at: created_at,
      updated_at: updated_at
    }
  end

  private

  # The signed-in account's own non-ended roster row, if any. The catalogue
  # uses this to render Joined / Request pending without a second request.
  def current_user_membership
    account_id = Current&.user&.account&.id
    return nil if account_id.nil?

    membership = group_memberships.where(account_id: account_id).where.not(status: "ended").order(:id).first
    return nil unless membership

    { id: membership.id, status: membership.status, role: membership.role }
  end

  def effective_default_location
    default_location || organisation&.default_location
  end

  def default_location_is_selectable
    return if default_location_id.blank? || default_location&.selectable?

    errors.add(:default_location, "must be active and verified")
  end

  def default_location_belongs_to_organisation
    return if default_location_id.blank? || organisation_id.blank?
    return if organisation&.locations&.where(id: default_location_id)&.exists?

    errors.add(:default_location, "must be one of the organisation's locations")
  end

  # Is this subject an active member of the organisation, whether the membership
  # row is keyed on its Account or on the profile itself?
  def subject_is_org_member?(memberable, organisation)
    scope = OrganisationMembership.active.where(organisation_id: organisation)
    case memberable
    when Account
      scope.where(account_id: memberable.id).exists?
    when PlayerProfile, CoachProfile
      scope.where(memberable_type: memberable.class.name, memberable_id: memberable.id).exists?
    else
      false
    end
  end

  def org_member_account_ids(organisation, account_ids)
    OrganisationMembership
      .where(organisation_id: organisation, account_id: account_ids, status: "active")
      .distinct
      .pluck(:account_id)
  end

  # Every active member has to be an active member of the group's organisation.
  # Ended memberships are excluded: somebody who left the club may legitimately
  # remain on a squad's history, and counting them would make a group permanently
  # unsavable for a fact nobody can change. Profile-keyed members are checked the
  # same way account-keyed ones are, so an accountless profile on the roster must
  # itself belong to the organisation.
  def members_share_the_organisation
    return if organisation_id.nil?

    active = group_memberships.active
    account_ids = active.map(&:account_id).compact.uniq
    profile_memberables = active.filter_map do |membership|
      membership.memberable unless membership.account_id.present?
    end
    return if account_ids.empty? && profile_memberables.empty?
    return if shares_organisation?([], organisation_id, account_ids: account_ids,
                                   memberables: profile_memberables)

    errors.add(:organisation,
               "does not match everyone on the roster — a group is members who share one organisation")
  end
end
