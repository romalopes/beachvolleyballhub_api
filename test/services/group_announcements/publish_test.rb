require "test_helper"

# GroupAnnouncements::Publish (IDENTITY-291 Phase 3): owner-only publishing and
# fan-out scheduling.
module GroupAnnouncements
  class PublishTest < ActiveSupport::TestCase
    include ActiveJob::TestHelper

    setup do
      # u19_squad: accounts(:two) is the active owner, accounts(:one) a member.
      @group = groups(:u19_squad)
      @owner = accounts(:two)
      @member = accounts(:one)
    end

    test "the current owner publishes and the fan-out job is scheduled" do
      announcement = nil

      assert_enqueued_with(job: GroupAnnouncementFanoutJob, args: ->(job_args) { job_args.first.is_a?(Integer) }) do
        announcement = GroupAnnouncements::Publish.new(group: @group, author: @owner, body: "  Meet at the courts  ").call
      end

      assert_equal "Meet at the courts", announcement.body
      assert_equal @group.id, announcement.group_id
      assert_equal @owner.id, announcement.author_id
    end

    test "a non-owner member cannot publish, even by calling the service directly" do
      error = assert_raises(ActiveRecord::RecordInvalid) do
        GroupAnnouncements::Publish.new(group: @group, author: @member, body: "usurpation").call
      end

      assert_includes error.message, "Only the current group owner can publish an announcement"
      assert_equal 1, GroupAnnouncement.count
    end

    test "an archived group cannot receive announcements" do
      @group.update!(status: "archived")

      error = assert_raises(ActiveRecord::RecordInvalid) do
        GroupAnnouncements::Publish.new(group: @group, author: @owner, body: "too late").call
      end

      assert_includes error.message, "archived"
    end

    test "an emptied body is rejected by the model" do
      assert_raises(ActiveRecord::RecordInvalid) do
        GroupAnnouncements::Publish.new(group: @group, author: @owner, body: "   ").call
      end
    end
  end
end
