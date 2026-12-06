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
    record.owner?(user) || admin? || curator?
  end

  # Owner may change visibility
  def change_visibility?
    record.owner?(user) || admin? || curator?
  end

  # Owner may attach/remove avatar and cover image
  def avatar?
    owner? || admin?
  end
  def cover_image?
    owner? || admin?
  end

  # Admin may manage any profile
  def manager?
    admin? || curator?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless user

      # Anonymous viewers see only public profiles
      if user.nil?
        scope.where(profile_visibility: "public")
      else
        # Signed-in users see their own + public + admin/curator
        scope.where(
          Arel.sql(
            "#{AccountProfile.table_name}.account_id = #{user.account.id}
               OR #{AccountProfile.table_name}.profile_visibility = 'public'
               OR #{user.admin?} OR #{user.curator?}"
          )
        )
      end
    end
  end
end