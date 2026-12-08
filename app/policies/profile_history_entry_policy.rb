# Policy for ProfileHistoryEntry - self-reported sporting history.
#
# Ownership: only the profile owner (or admin/curator) may create/edit/delete.
# Public visibility: if an entry has visibility: public AND its parent
# AccountProfile is public, the entry may appear on the public profile page.
class ProfileHistoryEntryPolicy < ApplicationPolicy
  # Creator (owner) may manage their own entries
  def create?
    record.owner?(user) || admin? || curator?
  end

  # Owner may edit their own entries
  def update?
    record.owner?(user) || admin? || curator?
  end

  # Owner may delete their own entries
  def destroy?
    record.owner?(user) || admin? || curator?
  end

  # Public entries from a public profile are visible to anyone
  def show?
    record.publicly_visible? || record.owner?(user) || admin? || curator?
  end

  # Admin may manage any entries
  def manager?
    admin? || curator?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless user

      # Owner sees their own entries + admin/curator sees all
      if user.admin? || user.curator?
        scope.all
      else
        scope.where(
          Arel.sql(
            "#{ProfileHistoryEntry.table_name}.player_profile_id IN (
              SELECT id FROM player_profiles WHERE account_id = #{user.account.id}
            ) OR
            #{ProfileHistoryEntry.table_name}.coach_profile_id IN (
              SELECT id FROM coach_profiles WHERE account_id = #{user.account.id}
            )"
          )
        )
      end
    end
  end
end