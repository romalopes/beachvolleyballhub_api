require "test_helper"

# Authorization rules for group announcements (IDENTITY-291 Phase 3).
#
# Pinned here: publishing belongs to the group's CURRENT owner resolved through
# the active owner membership (not created_by_id), members read, and nobody
# replies — there is no reply permission to broaden.
class GroupAnnouncementPolicyTest < ActiveSupport::TestCase
  setup do
    # u19_squad: accounts(:two) is the active owner, accounts(:one) a member.
    @announcement = group_announcements(:u19_training_change)
    @group = @announcement.group
  end

  test "the current owner may publish to the group" do
    assert GroupAnnouncementPolicy.new(accounts(:two).user, @group).create?
  end

  test "a non-owner member cannot publish, even through the API directly" do
    assert_not GroupAnnouncementPolicy.new(accounts(:one).user, @group).create?
  end

  test "an outsider cannot publish" do
    outsider = create_account!(first_name: "Outsider")

    assert_not GroupAnnouncementPolicy.new(outsider.user, @group).create?
  end

  test "owner and members may read; the record form also answers show?" do
    assert GroupAnnouncementPolicy.new(accounts(:two).user, @announcement).show?
    assert GroupAnnouncementPolicy.new(accounts(:one).user, @announcement).show?
    assert GroupAnnouncementPolicy.new(accounts(:one).user, @announcement).index?
  end

  test "a non-member cannot read the announcement" do
    outsider = create_account!(first_name: "Outsider")

    assert_not GroupAnnouncementPolicy.new(outsider.user, @announcement).show?
    assert_not GroupAnnouncementPolicy.new(outsider.user, @announcement).index?
  end

  test "only the author may edit or remove an announcement" do
    assert GroupAnnouncementPolicy.new(accounts(:two).user, @announcement).update?
    assert GroupAnnouncementPolicy.new(accounts(:two).user, @announcement).destroy?

    # A member (not the author) cannot rewrite somebody else's announcement.
    assert_not GroupAnnouncementPolicy.new(accounts(:one).user, @announcement).update?
    assert_not GroupAnnouncementPolicy.new(accounts(:one).user, @announcement).destroy?
  end

  test "ownership transfer moves the publish permission with the membership" do
    successor = accounts(:one)

    Group.transaction do
      # The partial unique index allows only one active owner: demote before
      # promoting, and reuse the member's existing roster row (§2.6).
      @group.group_memberships.owners.first.update!(role: "member")
      @group.group_memberships.active.find_by(account_id: successor.id).update!(role: "owner")
    end

    assert GroupAnnouncementPolicy.new(successor.user, @group).create?
    assert_not GroupAnnouncementPolicy.new(accounts(:two).user, @group).create?
  end

  test "the scope returns announcements of groups the account is active in" do
    scope = GroupAnnouncementPolicy::Scope.new(accounts(:one).user, GroupAnnouncement).resolve

    assert_includes scope.map(&:id), @announcement.id

    outsider = create_account!(first_name: "Outsider")
    assert_equal 0, GroupAnnouncementPolicy::Scope.new(outsider.user, GroupAnnouncement).resolve.count
    assert_equal 0, GroupAnnouncementPolicy::Scope.new(nil, GroupAnnouncement).resolve.count
  end
end
