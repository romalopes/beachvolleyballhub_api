module Api
  module V1
    # Group announcements (IDENTITY-291 Phase 3).
    #
    # An announcement is a text-only item owned by the group's CURRENT owner:
    # publish and edit are owner actions checked server-side against the active
    # owner membership on every request — never a client-supplied owner id, and
    # never the UI's visibility of the button. Members read the announcements of
    # groups they are active in; there is deliberately no reply endpoint.
    #
    # Recipients for notification fan-out are derived from *current* membership
    # by the fan-out job, not snapshotted here (plan §4.4).
    class GroupAnnouncementsController < ApplicationController
      include Pagination

      before_action :require_authentication
      before_action :set_group, only: %i[index create]
      before_action :set_announcement, only: %i[update destroy]

      # GET /api/v1/groups/:group_id/announcements
      #
      # Announcement history for a group, newest first. Members (and, per the
      # group's own read rules, staff) may read; outsiders get 403/404.
      def index
        return render json: { error: "Forbidden" }, status: :forbidden unless reader?

        announcements = @group.group_announcements.visible.ordered
        records, meta = paginate(announcements)

        render json: {
          data: records.map(&:as_payload),
          meta: meta
        }
      end

      # POST /api/v1/groups/:group_id/announcements
      #
      # Body: { body: "text" }. Owner-only, enforced again inside the service.
      def create
        authorize @group, :create?, policy_class: GroupAnnouncementPolicy

        announcement = GroupAnnouncements::Publish.new(
          group: @group, author: current_account, body: params[:body].to_s
        ).call

        render json: { announcement: announcement.as_payload }, status: :created
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # PATCH /api/v1/group_announcements/:id
      def update
        authorize @announcement, :update?

        @announcement.update!(body: params[:body].to_s.strip, edited_at: Time.current)
        Messaging::Broadcaster.announcement_updated(@announcement)
        render json: { announcement: @announcement.reload.as_payload }
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # DELETE /api/v1/group_announcements/:id
      #
      # Soft delete: notification history stays explicable (plan §4.5).
      def destroy
        authorize @announcement, :destroy?

        @announcement.update!(deleted_at: Time.current)
        Messaging::Broadcaster.announcement_removed(@announcement)
        render json: { announcement: @announcement.reload.as_payload }
      end

      private

      def current_account
        Current.user.account || raise(ActiveRecord::RecordNotFound)
      end

      def set_group
        @group = Group.find_by(id: params[:group_id]) ||
                 Group.find_by!(slug: params[:group_id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Group not found" }, status: :not_found
      end

      # The group's ordinary reader gate, mirroring GroupsController: active
      # members, plus curator/admin oversight. Publishing is separately gated by
      # the owner policy on create.
      def reader?
        return true if Current.user&.admin? || Current.user&.curator?

        @group.group_memberships.active.exists?(account_id: current_account.id)
      end

      # Scoped to announcements of groups the caller can read, so an id from
      # another group is a 404 rather than a way to act on somebody else's post.
      def set_announcement
        @announcement = GroupAnnouncement.joins(:group).visible.find(params[:id])
        return if readable?(@announcement)

        raise ActiveRecord::RecordNotFound
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Announcement not found" }, status: :not_found
      end

      def readable?(announcement)
        Current.user&.admin? || Current.user&.curator? ||
          announcement.group.group_memberships.active.exists?(account_id: current_account.id)
      end
    end
  end
end
