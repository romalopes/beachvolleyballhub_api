# Live updates for one group's announcements (IDENTITY-291 Phase 5).
#
# Streaming follows the group's read rules: current active members and
# curator/admin oversight may subscribe; everybody else is rejected before any
# announcement reaches the socket. The announcements themselves remain
# API-authorized — the channel only reduces latency.
class GroupAnnouncementChannel < ApplicationCable::Channel
  def subscribed
    group = Group.find_by(id: params[:group_id])
    account = current_user&.account
    allowed = group.present? && account.present? &&
              (Current.real_user&.admin? || Current.real_user&.curator? ||
               group.group_memberships.active.exists?(account_id: account.id))

    # `reject` alone does not halt the method — the stream_from below must not
    # run for a rejected subscription.
    reject and return unless allowed

    stream_from "group:#{group.id}:announcements"
  end
end
