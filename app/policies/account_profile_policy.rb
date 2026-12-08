# Policy for AccountProfile - the public identity of an Account.
#
# Anonymous users may see public profiles.  Owners and admins have full control.
class AccountProfilePolicy < ApplicationPolicy
  # Anonymous visitors may see public profiles
  def show?
    record.publicly_visible? || owner? || admin? || curator?
  end

  # Owner may edit their own profile
  def update?
    owner? || admin? || curator?
  end

  # Owner may change visibility
  def change_visibility?
    update?
  end

  # Owner may attach/remove avatar and cover image
  def avatar?
    update?
  end
  def cover_image?
    update?
  end

  # Admin may manage any profile
  def manager?
    admin? || curator?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.where(profile_visibility: "public") unless user
      return scope.all if user.admin? || user.curator?

      scope.where(profile_visibility: "public")
           .or(scope.where(account_id: user.account&.id))
    end
  end

  private

  def owner?
    user.present? && record.owner?(user)
  end
end