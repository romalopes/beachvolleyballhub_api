# Fans out in-app notifications for one published group announcement
# (IDENTITY-291 Phase 3).
#
# Reliability rules (mirroring ContactMessageDeliveryJob):
#   * only the announcement id crosses the queue boundary, so a retry survives a
#     redeploy;
#   * the announcement row is committed *before* this job is enqueued, so a
#     failure can never lose the announcement;
#   * membership is re-resolved at run time — a member who left between publish
#     and delivery is never notified (plan §4.4), and the publisher's
#     (account_id, event_key) uniqueness makes retries idempotent;
#   * batches keep large rosters from producing one oversized write;
#   * failures are logged without announcement text and re-raised, so Solid
#     Queue's retry policy and error monitoring see them.
class GroupAnnouncementFanoutJob < ApplicationJob
  queue_as :background

  retry_on StandardError, wait: :polynomially_longer, attempts: 3

  BATCH_SIZE = 500

  def perform(group_announcement_id)
    announcement = GroupAnnouncement.find_by(id: group_announcement_id)
    return if announcement.nil? || announcement.deleted?

    eligible_recipient_accounts(announcement).each_slice(BATCH_SIZE) do |batch|
      Notifications::WorkflowEvents.group_announcement_published(announcement, recipients: batch)
    end
  rescue StandardError => e
    Rails.logger.error(
      "[announcements] fan-out failed for announcement=#{group_announcement_id}: #{e.class}: #{e.message}"
    )
    raise
  end

  private

  # Active members of the group, resolved to Accounts — the author excluded, per
  # the same rule as private messages: nobody is notified about their own post.
  # A roster row may be keyed on the Account itself or on a Player/Coach profile
  # that has since been claimed by one; both count as the same person, so the
  # list is deduped by id. A profile with no account has nobody to notify.
  def eligible_recipient_accounts(announcement)
    announcement.group.group_memberships.active.includes(:memberable).filter_map do |membership|
      membership.account || (membership.memberable.respond_to?(:account) ? membership.memberable.account : nil)
    end.uniq
        .reject { |account| account.id == announcement.author_id }
  end
end
