require "test_helper"

# Domain rules for group announcements (IDENTITY-291 Phase 3).
class GroupAnnouncementTest < ActiveSupport::TestCase
  setup do
    @group = groups(:u19_squad)
  end

  test "body is required and bounded" do
    assert_not GroupAnnouncement.new(group: @group, author: accounts(:two), body: "").valid?
    assert_not GroupAnnouncement.new(group: @group, author: accounts(:two), body: "x" * 4_001).valid?
    assert GroupAnnouncement.new(group: @group, author: accounts(:two), body: "x" * 4_000).valid?
  end

  test "visible excludes soft-deleted announcements and ordered is newest first" do
    newest = @group.group_announcements.create!(author: accounts(:two), body: "Second post")

    assert_equal [ newest.id, group_announcements(:u19_training_change).id ],
                 @group.group_announcements.ordered.map(&:id)

    newest.update!(deleted_at: Time.current)
    assert_equal [ group_announcements(:u19_training_change).id ], @group.group_announcements.visible.map(&:id)
  end

  test "as_payload marks the edited state once edited_at is stamped" do
    announcement = group_announcements(:u19_training_change)
    assert_not announcement.as_payload[:edited]

    announcement.update!(edited_at: Time.current)
    assert announcement.reload.as_payload[:edited]
  end
end
