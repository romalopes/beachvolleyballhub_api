# Publishes a group announcement (IDENTITY-291 Phase 3).
#
# Rules:
#   * only the group's CURRENT owner may publish — checked against the active
#     owner membership (`Group#owner?`), never `created_by_id` and never a
#     client-supplied owner id;
#   * the announcement is stored once against the Group, never copied per member;
#   * recipients are the *active* members at publish time — pending and ended
#     memberships receive nothing (plan §4.4);
#   * notification fan-out is a background job keyed by the announcement id, so
#     publishing a large group never blocks the request and a job retry cannot
#     duplicate notifications (the publisher's event_key dedupes).
#
# The author is always the authenticated account passed in — never a client value.
module GroupAnnouncements
  class Publish
    include InvalidRecord

    def initialize(group:, author:, body:)
      @group = group
      @author = author
      @body = body
    end

    def call
      validate!

      announcement = group.group_announcements.create!(author: author, body: body.to_s.strip)

      # Outside the model transaction: the persisted announcement is the source
      # of truth; delivery problems are delivery problems, not content loss.
      GroupAnnouncementFanoutJob.perform_later(announcement.id)
      Messaging::Broadcaster.announcement_published(announcement)

      announcement
    end

    private

    attr_reader :group, :author, :body

    def validate!
      raise_invalid!(GroupAnnouncement.new, "Only the current group owner can publish an announcement") \
        unless group.owner_membership&.account_id == author.id
      raise_invalid!(GroupAnnouncement.new, "This group is archived and cannot receive announcements") \
        if group.archived?
    end
  end
end
