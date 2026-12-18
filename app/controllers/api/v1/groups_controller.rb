module Api
  module V1
    # Named sets of players a coach or club organizes to run sessions against.
    #
    # A group is a selection aid (plan §2 / D23): membership confers no
    # authorization or access of its own, so it carries no status or attendance.
    # Archive-not-delete: a group that has run assessment sessions cannot be
    # destroyed (preventing orphaned history); it must be archived instead.
    #
    # Full catalogue read access is open to training managers
    # (coach/curator/admin). Authenticated users also have a narrow `joinable`
    # catalogue containing active, visible groups in organisations they belong to.
    # Any player, coach, curator, or admin may create a group; later mutation stays
    # subject to the ownership and management rules below. Private groups observe
    # soft visibility: hidden from other coaches unless administrator or curator.
    class GroupsController < ApplicationController
      include ContentAuthorization
      include Pagination

      before_action :require_authentication
      before_action :require_training_manager!, except: %i[index create show update destroy join leave member_candidates add_members remove_member update_member end_member add_created_profile_membership remove_created_profile_membership]
      before_action :require_group_index_access!, only: :index
      before_action :require_group_creator!, only: :create
      # add_members/remove_member are not training-manager or content-creator gated:
      # roster writes stay protected by check_visibility!, shares_organisation?, and
      # the (broadened) authorize_owner! gate below.
      before_action :set_group, only: %i[show update destroy member_candidates add_members remove_member
                                          join leave approve_member reject_member update_member end_member
                                          add_created_profile_membership remove_created_profile_membership]
      before_action :require_group_reader!, only: :show
      before_action :check_visibility!, only: %i[show update destroy member_candidates add_members remove_member join leave add_created_profile_membership remove_created_profile_membership]
      before_action :authorize_owner!, only: %i[member_candidates add_members remove_member update_member end_member]

      before_action :authorize_management!, only: %i[update destroy]

      def index
        groups = group_scope
                 .ordered
                 .includes(:created_by, :group_memberships, :organisation)

        groups = joinable_group_scope(groups) if joinable_index?

        if params[:q].present?
          term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:q].to_s)}%"
          groups = groups.where("groups.name ILIKE :t OR groups.description ILIKE :t", t: term)
        end

        if params[:organisation_id].present?
          groups = groups.where(organisation_id: params[:organisation_id])
        end

        # `include_private` widens the catalogue to other coaches' private
        # groups; that flag is meaningful only for training managers. Any
        # other reader (including the organisation-scoped path opened in
        # `require_group_index_access!`) is always visibility-scoped.
        if joinable_index? || !params[:include_private].present? ||
           !Current.user&.content_manager?
          groups = groups.visible_to(Current.user)
        end

        if params[:mine].present?
          groups = groups.owned_by(Current.user)
        end

        records, meta = paginate(groups)

        render json: {
          data: records.map { |g| serialize_summary(g) },
          groups: records.map { |g| serialize_summary(g) },
          meta: meta
        }
      end

      def show
        render json: {
          group: serialize_detail(@group)
        }
      end

      def create
        @group = Group.new(group_params)
        @group.created_by = Current.user

        # A group normally belongs to an organisation the caller is actually *in*.
        # Site oversight (admin/curator) may create one for any organisation.
        if @group.organisation_id.present? &&
           !can_create_for_any_organisation? &&
           !active_member_of?(@group.organisation_id)
          return render json: {
            errors: [ "You must be an active member of that organisation to create a group for it." ]
          }, status: :forbidden
        end

        Group.transaction do
          account = ProfileOwnership.account_for(Current.user)
          @group.save!
          @group.group_memberships.create!(
            account: account, role: "owner", status: "active", joined_at: Time.current
          )
          assign_account_ids(Array(params[:account_ids])) if params[:account_ids].present?
          assign_memberables(Array(params[:memberables])) if params[:memberables].present?
        end
        render json: { group: serialize_detail(@group.reload) }, status: :created
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      def update
        # Re-pointing the group at an organisation needs the same standing as
        # choosing it in the first place: the model then checks the roster still
        # shares it.
        if params.dig(:group, :organisation_id).present? &&
           !active_member_of?(params.dig(:group, :organisation_id))
          return render json: {
            errors: [ "You must be an active member of that organisation to move this group to it." ]
          }, status: :forbidden
        end

        roster_present = params.key?(:account_ids) || params.key?(:memberables)
        if roster_present
          # Checked against the organisation this request *would* leave the group in,
          # and against the roster it *would* leave — a group being moved and
          # re-rostered together has to be judged as a whole, or the order of two
          # writes would decide whether the rule holds.
          proposed_accounts = params.key?(:account_ids) ? Array(params[:account_ids]).map(&:to_i) : @group.group_memberships.active.where.not(account_id: nil).pluck(:account_id)
          @group.group_memberships.owners.each do |membership|
            proposed_accounts << membership.account_id if membership.account_id
          end
          proposed_memberables = params.key?(:memberables) ? resolve_memberables(Array(params[:memberables])) : []
          return if performed?
          target_organisation = params.dig(:group, :organisation_id).presence ||
                                @group.organisation_id

          unless @group.shares_organisation?([], target_organisation,
                                             account_ids: proposed_accounts.uniq,
                                             memberables: proposed_memberables)
            return render json: {
              errors: [ "The roster must contain only active members of this group's organisation." ]
            }, status: :unprocessable_entity
          end
        end

        if @group.update(group_params)
          sync_roster(Array(params[:account_ids]), Array(params[:memberables])) if roster_present

          render json: { group: serialize_detail(@group.reload) }
        else
          render json: { errors: @group.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def destroy
        if @group.assessment_sessions.exists?
          return render json: {
            errors: [ "Cannot delete group that has associated assessment sessions. Archive it instead." ]
          }, status: :unprocessable_entity
        end

        @group.destroy!
        render json: { message: "Group deleted successfully", id: @group.id }
      end

      def member_candidates
        term = params[:q].to_s.strip
        return render json: { data: [] } if term.length < 2 || @group.organisation_id.blank?

        candidates = account_member_candidates(term) + profile_member_candidates(PlayerProfile, term) + profile_member_candidates(CoachProfile, term)
        candidates = candidates.uniq { |candidate| [ candidate[:memberable_type], candidate[:memberable_id] ] }
                               .sort_by { |candidate| [ candidate[:display_name].to_s.downcase, candidate[:memberable_type], candidate[:memberable_id] ] }
                               .first(25)

        render json: { data: candidates }
      end

      # Add one or more members to the group's roster. Members may be Accounts
      # (`account_ids`/`account_id`) or an accountless PlayerProfile/CoachProfile
      # (`memberable_type` + `memberable_id`), so a squad can hold somebody the
      # staff just recorded before they ever claim an account (§4.4).
      def add_members
        account_ids = Array(params[:account_ids] || params[:account_id]).compact.map(&:to_i)
        memberable = resolve_memberable
        return if performed?

        if account_ids.empty? && memberable.nil?
          return render json: { errors: [ "No roster members specified" ] }, status: :unprocessable_entity
        end

        # The rule that makes a group "members who share an Organisation" (§10): only
        # somebody actually in it can be added. 422 rather than 403 — the request
        # was well formed, the subject simply does not belong.
        unless @group.shares_organisation?([], @group.organisation_id,
                                           account_ids: account_ids, memberables: [ memberable ].compact)
          return render json: {
            errors: [ "Each roster member must be an active member of this group's organisation." ]
          }, status: :unprocessable_entity
        end

        added = 0
        added += assign_account_ids(account_ids) if account_ids.present?
        added += 1 if memberable.present? && assign_memberable(memberable)

        render json: {
          group: serialize_detail(@group.reload),
          added: added
        }
      end

      # Narrow creator-managed counterpart to the owner-only roster endpoint. The
      # caller may add only the exact PlayerProfile/CoachProfile they recorded.
      def add_created_profile_membership
        member = created_profile_memberable
        return if performed?

        unless @group.shares_organisation?([], @group.organisation_id, memberables: [ member ])
          return render json: { errors: [ "Each roster member must be an active member of this group's organisation." ] }, status: :unprocessable_entity
        end

        added = assign_memberable(member) ? 1 : 0
        if added.zero?
          membership = @group.group_memberships.find_by(memberable: member)
          return render json: { error: "This profile is already a member of this group.", membership: membership_payload(membership) }, status: :conflict
        end

        render json: { group: serialize_detail(@group.reload), added: added }, status: :created
      end

      def remove_created_profile_membership
        member = created_profile_memberable
        return if performed?

        membership = @group.group_memberships.active.find_by(memberable: member)
        return render(json: { errors: [ "This profile is not active in this group." ] }, status: :not_found) unless membership

        membership.end_membership!
        render json: { removed: true, membership_id: membership.id }
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # End a membership rather than removing the row (§2.5). The account stays on
      # the roster as history, which is what keeps a past assessment explicable.
      def remove_member
        account_id = params[:account_id].presence&.to_i || params[:person_id].presence&.to_i
        membership = @group.group_memberships.active.find_by(account_id: account_id)

        unless membership
          return render json: { errors: [ "That roster member is not active in this group" ] },
                        status: :not_found
        end

        # The one active owner is not walk-away-able: a group with no owner cannot
        # be managed by anybody, which is the failure §2.6 exists to prevent.
        if membership.owner?
          return render json: {
            errors: [ "The group's owner cannot be removed. Give the group another owner first." ]
          }, status: :unprocessable_entity
        end

        membership.end_membership!

        render json: {
          group: serialize_detail(@group.reload),
          removed: account_id
        }
      end

      # You add yourself. Distinct from `add_members`, which the group's owner does
      # to *somebody else* and which is owner-gated — joining writes your own row,
      # so it deliberately sits outside `authorize_owner!` rather than widening it.
      #
      # Role is fixed at `member`: self-granting `owner` or `coach` is precisely
      # the escalation this must not allow. The owner still assigns roles after.
      def join
        account = Current.user&.account
        if account.nil?
          return render json: {
            errors: [ "Your account is not ready to join a group." ]
          }, status: :unprocessable_entity
        end

        if @group.archived?
          return render json: {
            errors: [ "This group is archived and is not accepting members." ]
          }, status: :unprocessable_entity
        end

        # The §10 rule — a roster is members who share the group's organisation —
        # binds a self-service join exactly as it binds `add_members`. 422 rather
        # than 403: the request was well formed, the account simply is not in the club.
        if @group.organisation_id.present? &&
           !@group.shares_organisation?([], @group.organisation_id, account_ids: [ account.id ])
          return render json: {
            errors: [ "You must be an active member of this group's organisation to join it." ]
          }, status: :unprocessable_entity
        end

        existing = @group.group_memberships.find_by(account: account)

        # Already on the roster: 409 — well-formed request, conflicting state. A
        # `pending` row is recorded but not yet active, so it counts as already
        # having asked rather than as a reason to ask again.
        if existing && !existing.ended?
          return render json: {
            error: "You are already a member of this group.",
            membership: membership_payload(existing)
          }, status: :conflict
        end

        # Re-joining after leaving reactivates the same row rather than adding a
        # second one, so the earlier stint's history stays on the record — the same
        # rule `assign_account_ids` already follows (unique index across statuses).
        membership = existing || @group.group_memberships.build(account: account)
        membership.role = "member"
        membership.status = @group.approval_required? ? "pending" : "active"
        # A request that awaits approval has not joined yet: `joined_at` belongs to
        # the stint that is actually underway, and `activate!` stamps it on approval.
        membership.joined_at ||= Time.current if membership.status == "active"
        membership.left_at = nil

        if membership.save
          Notifications::WorkflowEvents.membership_requested(@group, membership, actor: account) if membership.pending?
          render json: { membership: membership_payload(membership) }, status: :created
        else
          render json: { errors: membership.errors.full_messages },
                 status: :unprocessable_entity
        end
      end

      # Self-service leave: the signed-in account ends its own active membership.
      # A sole owner cannot leave; an owner with other active members transfers
      # ownership to the earliest remaining active member in the same transaction.
      def leave
        account = Current.user&.account
        if account.nil?
          return render json: { errors: [ "Your account is not ready." ] }, status: :unprocessable_entity
        end

        membership = @group.group_memberships.active.find_by(account: account)
        if membership.nil?
          return render json: { errors: [ "You are not an active member of this group." ] }, status: :not_found
        end

        new_owner_membership_id = nil
        unless membership.owner?
          membership.end_membership!
          render json: { removed: false, membership_id: membership.id, new_owner_membership_id: nil }
          return
        end

        successor = @group.group_memberships.active
                                         .where.not(id: membership.id)
                                         .order(Arel.sql("joined_at ASC NULLS LAST, id ASC"))
                                         .first
        unless successor
          return render json: { errors: [ "You are the only member and cannot leave this group." ] }, status: :unprocessable_entity
        end

        Group.transaction do
          # The partial unique index allows only one active owner, so the
          # departing owner must be demoted before the successor is promoted.
          membership.update!(role: "member")
          successor.update!(role: "owner")
          new_owner_membership_id = successor.id
          membership.end_membership!
        end

        render json: {
          removed: false,
          membership_id: membership.id,
          new_owner_membership_id: new_owner_membership_id
        }
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # Approve a pending self-service join request. The group's owner plus
      # curator/admin oversight may approve — `Group#approvable_by?` is the single
      # source of that rule.
      def approve_member
        membership = find_membership
        return if performed?

        unless @group.approvable_by?(Current.user)
          return render json: {
            errors: [ "Only this group's owner, a curator or an admin can approve requests." ]
          }, status: :forbidden
        end

        unless membership.pending?
          return render json: { errors: [ "Only pending requests can be approved." ] }, status: :unprocessable_entity
        end

        # Re-checked at approval, not only at join: the club may have moved the
        # group or the requester's membership may have ended since the ask.
        if @group.organisation_id.present? &&
           !@group.shares_organisation?([], @group.organisation_id, account_ids: [ membership.account_id ])
          return render json: {
            errors: [ "That account is no longer an active member of this group's organisation." ]
          }, status: :unprocessable_entity
        end

        membership.activate!
        Notifications::WorkflowEvents.membership_decided(
          @group, membership, actor: Current.user.account, decision: "approved"
        )
        render json: { membership: membership_payload(membership) }
      end

      # Reject (withdraw) a pending self-service join request. The requester may
      # cancel their own request; approvers may reject it. A `pending` row records
      # no stint, so it is removed like any other unanswered request.
      def reject_member
        membership = find_membership
        return if performed?

        approver = @group.approvable_by?(Current.user)
        requester = membership.account_id == Current.user&.account&.id
        unless approver || requester
          return render json: { errors: [ "Only the requester or an approver can reject this request." ] }, status: :forbidden
        end

        unless membership.pending?
          return render json: { errors: [ "Only pending requests can be rejected." ] }, status: :unprocessable_entity
        end

        membership_id = membership.id
        # Notify the requester only when an approver rejected them (a requester
        # withdrawing their own request needs no message).
        if approver
          Notifications::WorkflowEvents.membership_decided(
            @group, membership, actor: Current.user.account, decision: "rejected"
          )
        end
        membership.destroy!
        render json: { removed: true, membership_id: membership_id }
      end

      # PATCH /groups/:group_id/memberships/:membership_id
      # Update a member's role (owner, coach, member). This is a roster-management
      # action, so it uses the same group-owner gate as add/remove rather than
      # the generic training-manager gate.
      def update_member
        membership = find_membership
        return if performed?

        new_role = params[:role]
        unless GroupMembership::ROLES.include?(new_role)
          return render json: { errors: [ "Invalid role. Must be one of: #{GroupMembership::ROLES.join(', ')}" ] }, status: :unprocessable_entity
        end

        # Cannot change own role via this endpoint (prevents self-demotion)
        if membership.account_id == Current.user&.account&.id
          return render json: { errors: [ "You cannot change your own role." ] }, status: :forbidden
        end

        # If group has organisation, validate the member belongs to it
        if @group.organisation_id.present? && membership.account_id.present?
          unless @group.shares_organisation?([], @group.organisation_id, account_ids: [ membership.account_id ])
            return render json: { errors: [ "Member must belong to the group's organisation." ] }, status: :forbidden
          end
        end

        # Handle ownership transfer: only one active owner allowed
        if new_role == "owner"
          current_owner = @group.group_memberships.owners.first
          if current_owner && current_owner.id != membership.id
            # Demote current owner to member
            current_owner.update!(role: "member")
          end
        elsif membership.owner?
          # Trying to demote the current owner - require another owner to be set
          return render json: { errors: [ "Cannot demote the owner without assigning a new owner." ] }, status: :unprocessable_entity
        end

        membership.update!(role: new_role)
        render json: membership_payload(membership)
      end

      # DELETE /groups/:group_id/memberships/:membership_id
      # Remove a member from the group (end membership)
      def end_member
        membership = find_membership
        return if performed?

        # Cannot remove yourself via this endpoint (use leave_group instead)
        if membership.account_id == Current.user&.account&.id
          return render json: { errors: [ "You cannot remove yourself. Use the leave action instead." ] }, status: :forbidden
        end

        # Cannot remove the owner
        if membership.owner?
          return render json: { errors: [ "Cannot remove the group owner. Transfer ownership first." ] }, status: :forbidden
        end

        membership.end_membership!
        render json: { removed: true, membership_id: membership.id }
      end

      private

      # The pending/reviewable row addressed by `membership_id` in the URL. Scoped
      # to this group, so an id from another roster is a 404 rather than a way to
      # act on somebody else's membership.
      def find_membership
        membership = @group.group_memberships.find_by(id: params[:membership_id])
        return membership if membership

        render json: { errors: [ "That member is not on this group's roster" ] },
               status: :not_found
        nil
      end

      # One response shape for join/approve: the fields a client needs to render
      # the roster row it just created or changed, without the whole detail payload.
      def membership_payload(membership)
        {
          id: membership.id,
          group_id: membership.group_id,
          account_id: membership.account_id,
          name: membership.player_name,
          role: membership.role,
          status: membership.status,
          joined_at: membership.joined_at,
          left_at: membership.left_at
        }
      end

      def group_scope
        return Group.active if joinable_index?

        status = params[:status].presence
        if status == "all"
          Group.all
        elsif status.present?
          Group.where(status: status)
        else
          Group.active
        end
      end

      # The ordinary catalogue remains a training-management resource. The narrow
      # joinable mode is self-service: any authenticated account can discover only
      # active groups belonging to organisations where one of its account/profile
      # subjects has an active membership.
      def require_group_index_access!
      return true if Current.user.present?

        # An organisation detail page lists that organisation's groups for any
        # signed-in visitor. The scope below still applies `visible_to`, so a
        # non-manager only ever sees shared groups (plus their own private
        # ones) inside the requested organisation — never the full catalogue.
        return true if Current.user && params[:organisation_id].present?

        render_unauthorized_or_forbidden
        false
      end

      def joinable_index?
        ActiveModel::Type::Boolean.new.cast(params[:joinable])
      end

      def joinable_group_scope(groups)
        organisation_ids = OrganisationMembership
                           .for_user_subjects(Current.user)
                           .active
                           .select(:organisation_id)
        current_group_ids = GroupMembership
                            .for_user_subjects(Current.user)
                            .where.not(status: "ended")
                            .select(:group_id)

        groups.where(organisation_id: organisation_ids).where.not(id: current_group_ids)
      end

      def set_group
        @group = Group.includes(:created_by, group_memberships: :account)
                      .find_by(id: params[:id]) ||
                 Group.includes(:created_by, group_memberships: :account)
                      .find_by!(slug: params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Group not found" }, status: :not_found
      end

      def check_visibility!
        return if @group.nil?
        return if @group.visible_to_user?(Current.user)

        render json: { error: "Group not found" }, status: :not_found
      end

      def require_group_reader!
        return if Current.user&.content_manager?
        return if @group&.group_memberships&.active&.exists?(account_id: Current.user&.account&.id)
        return if @group&.organisation && OrganisationAccess.can_read?(@group.organisation, Current.user)

        render json: { error: "Forbidden" }, status: :forbidden
      end

      def authorize_management!
        return if @group.manageable_by?(Current.user)

        render json: { error: "Only the group owner, an admin or a curator can edit, archive or delete this group." }, status: :forbidden
      end

      def authorize_owner!
        return if @group.nil?
        return if Current.user&.admin? || @group.owner?(Current.user)
        return if Current.user&.curator?
        return if @group&.organisation && OrganisationAccess.can_manage_members?(@group.organisation, Current.user)

        render json: { error: "Forbidden" }, status: :forbidden
      end

      def account_member_candidates(term)
        pattern = "%#{ActiveRecord::Base.sanitize_sql_like(term)}%"
        Account.joins(:contact_detail)
               .where("contact_details.first_name ILIKE :q OR contact_details.last_name ILIKE :q OR CONCAT_WS(' ', contact_details.first_name, contact_details.last_name) ILIKE :q", q: pattern)
               .order("contact_details.last_name", "contact_details.first_name", :id)
               .limit(25)
               .map { |account| member_candidate_payload(account, "Account") }
      end

      def profile_member_candidates(klass, term)
        pattern = "%#{ActiveRecord::Base.sanitize_sql_like(term)}%"
        klass.visible_to(Current.user)
             .active
             .where(account_id: nil)
             .where("display_name ILIKE ?", pattern)
             .order(Arel.sql("LOWER(display_name)"), :id)
             .limit(25)
             .map { |profile| member_candidate_payload(profile, klass.name) }
      end

      def member_candidate_payload(member, type)
        {
          id: "#{type}:#{member.id}",
          memberable_type: type,
          memberable_id: member.id,
          account_id: member.is_a?(Account) ? member.id : nil,
          player_profile_id: member.is_a?(PlayerProfile) ? member.id : nil,
          coach_profile_id: member.is_a?(CoachProfile) ? member.id : nil,
          display_name: member.full_name,
          member_type_label: type.underscore.humanize,
          account_status: member.respond_to?(:account_status) ? member.account_status : (member.claimed? ? "connected" : "unclaimed")
        }
      end

      def group_params
        params.require(:group).permit(:name, :description, :visibility, :status,
                                      :organisation_id, :default_location_id,
                                      # Join policy, same split as organisations: open
                                      # joins are immediate, approval-required ones
                                      # become a `pending` row the owner reviews.
                                      :requires_approval)
      end

      # Is this caller active in that organisation, either directly as the Account
      # or through one of their linked Player/Coach profiles?
      def active_member_of?(organisation_id)
        OrganisationMembership.where(
          organisation_id: organisation_id.to_i,
          status: "active"
        ).for_user_subjects(Current.user).exists?
      end

      def can_create_for_any_organisation?
        Current.user.admin? || Current.user.curator?
      end

      # Adds accounts, re-activating an ended membership rather than adding a second
      # row for the same account: the unique index is on (group_id, account_id) across
      # all statuses, so a re-join that inserted would collide — and the first
      # stint's history has to stay on the record anyway (mirrors
      # organisation_memberships §4.4).
      def assign_account_ids(ids)
        added = 0
        Account.where(id: ids.map(&:to_i).uniq).find_each do |account|
          membership = @group.group_memberships.find_by(account_id: account.id)
          if membership.nil?
            @group.group_memberships.create!(account: account, joined_at: Time.current)
            added += 1
          elsif membership.ended?
            membership.update!(status: "active", left_at: nil)
            added += 1
          end
        end
        added
      end

      def sync_account_ids(ids)
        target_ids = ids.map(&:to_i).to_set
        @group.group_memberships.owners.each { |membership| target_ids << membership.account_id if membership.account_id }
        valid_ids = Account.where(id: target_ids.to_a).pluck(:id).to_set
        @group.group_memberships.active.where.not(account_id: nil).where.not(account_id: valid_ids.to_a)
              .find_each { |membership| membership.end_membership! }
        assign_account_ids(valid_ids.to_a)
      end

      # Full roster sync across both subject kinds: account rows plus
      # accountless profile rows. Owners are always kept, whatever the caller
      # sent. Profile rows not in the target list are ended, matching accounts.
      def sync_roster(account_ids, memberables_params)
        memberables = resolve_memberables(Array(memberables_params))
        return if performed?

        sync_account_ids(Array(account_ids))
        return if performed?

        targets = memberables.map { |m| [ m.class.name, m.id ] }.to_set
        @group.group_memberships.active
              .where(memberable_type: %w[PlayerProfile CoachProfile])
              .where(account_id: nil)
              .find_each do |membership|
          unless targets.include?([ membership.memberable_type, membership.memberable_id ])
            membership.end_membership!
          end
        end
        assign_memberables(Array(memberables_params))
      end

      # Resolve `[{type, id}]` memberable payloads, rendering 422/404 on the
      # first bad entry so a typo cannot silently add nobody.
      def resolve_memberables(entries)
        entries.filter_map do |entry|
          type = entry[:type].presence || entry["type"].presence
          id = entry[:id].presence || entry["id"].presence
          unless %w[PlayerProfile CoachProfile].include?(type) && id.present?
            render json: { errors: [ "Choose a PlayerProfile or CoachProfile member." ] },
                   status: :unprocessable_entity
            return nil
          end
          member = type.safe_constantize&.find_by(id: id)
          if member.nil?
            render json: { errors: [ "#{type.underscore.humanize} not found" ] }, status: :not_found
            return nil
          end
          member
        end
      end

      # Adds accountless profile subjects, re-activating ended rows rather than
      # inserting duplicates (same rule `assign_account_ids` follows).
      def assign_memberables(entries)
        added = 0
        Array(entries).each do |entry|
          type = entry[:type].presence || entry["type"].presence
          id = (entry[:id].presence || entry["id"].presence)&.to_i
          next unless %w[PlayerProfile CoachProfile].include?(type) && id.present?

          member = type.safe_constantize&.find_by(id: id)
          next if member.nil?
          added += 1 if assign_memberable(member)
        end
        added
      end

      # Resolve a profile subject (PlayerProfile/CoachProfile) from
      # `memberable_type` + `memberable_id`, or nil when none was sent. Renders a
      # 422 and returns nil for an unknown type or id so a typo cannot silently
      # add nobody.
      def resolve_memberable
        type = params[:memberable_type].presence
        return nil if type.nil?

        id = params[:memberable_id].presence&.to_i
        klass = GroupMembership::MEMBERABLE_TYPES.include?(type) ? type.safe_constantize : nil
        record = klass&.find_by(id: id)
        if record.nil?
          render json: { errors: [ "That roster member could not be found." ] }, status: :unprocessable_entity
          return nil
        end
        record
      end

      def created_profile_memberable
        member = resolve_memberable
        return if performed?

        unless member.is_a?(PlayerProfile) || member.is_a?(CoachProfile)
          return render json: { errors: [ "Choose a PlayerProfile or CoachProfile member." ] }, status: :unprocessable_entity
        end
        return member if ProfileOwnership.created_by?(member, Current.user)

        render json: { error: "Forbidden" }, status: :forbidden
        nil
      end

      # Adds a profile-keyed subject, re-activating an ended membership rather
      # than inserting a second row (the subject index is on
      # (group_id, memberable_type, memberable_id) across all statuses, so a
      # re-join would collide — mirrors assign_account_ids).
      def assign_memberable(memberable)
        membership = @group.group_memberships.find_by(
          memberable_type: memberable.class.name, memberable_id: memberable.id
        )
        if membership.nil?
          @group.group_memberships.create!(memberable: memberable, joined_at: Time.current)
          true
        elsif membership.ended?
          membership.update!(status: "active", left_at: nil)
          true
        else
          false
        end
      end

      def serialize_summary(group)
        group.metadata
      end

      def serialize_detail(group)
        members = group.group_memberships.sort_by(&:id).map do |membership|
          account = membership.account
          # A profile-keyed subject (an accountless PlayerProfile/CoachProfile) is
          # the subject itself; an account-keyed one carries its optional player
          # profile. Either way these may be nil (§2.2 / §4.4).
          profile = membership.memberable if membership.memberable_type.in?(%w[PlayerProfile CoachProfile])
          player = account&.player_profiles&.first || (profile if profile.is_a?(PlayerProfile))
          {
            id: membership.id,
            account_id: membership.account_id,
            memberable_type: membership.memberable_type,
            memberable_id: membership.memberable_id,
            name: membership.player_name,
            player_profile_id: player&.id,
            self_reported_level: player&.self_reported_level,
            preferred_function: player&.preferred_function,
            preferred_position: player&.preferred_position,
            email: account&.email,
            role: membership.role,
            status: membership.status,
            joined_at: membership.joined_at,
            left_at: membership.left_at
          }
        end

        # `players` kept as an alias of `members` for now: it is the same list, and
        # dropping it in the same change as the key rename would break callers for
        # no gain. It goes when the SPA is moved over.
        group.metadata.merge(
          members: members,
          players: members
        )
      end
    end
  end
end
