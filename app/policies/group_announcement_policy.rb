# Authorization for group announcements (IDENTITY-291 §4.3).
#
# The stated product rule is owner-only publishing: the CURRENT owner of the
# Group — `Group#owner?`, which reads the active owner membership rather than
# `created_by_id`, so ownership transfers are honoured — may publish. Members may
# read the announcements of groups they are currently entitled to access.
# Nobody replies in this implementation, so there is deliberately no reply
# permission to broaden.
#
# `record` is a Group for create? and a GroupAnnouncement for the rest; both
# shapes are checked explicitly rather than assumed.
class GroupAnnouncementPolicy < ApplicationPolicy
  def create?
    return false unless record.is_a?(Group)

    owner?(record)
  end

  def index?   = member?
  def show?    = member? || author?
  def update?  = author?
  def destroy? = author?

  class Scope < ApplicationPolicy::Scope
    # Current members see the announcements of groups they are active in — the
    # same membership snapshot rule the read endpoints use. Visibility of the
    # group itself is the caller's concern (the group show gate already ran).
    def resolve
      account = user&.account
      return scope.none if account.nil?

      scope.visible.where(group_id: GroupMembership.active
                                                .where(account_id: account.id)
                                                .select(:group_id))
    end
  end

  private

  # The current owner, resolved through the membership — never created_by_id.
  def owner?(group)
    group.owner?(user)
  end

  def member?
    account.present? && record.is_a?(GroupAnnouncement) &&
      record.group.group_memberships.active.exists?(account_id: account.id)
  end

  def author?
    account.present? && record.is_a?(GroupAnnouncement) && record.author_id == account.id
  end
end
