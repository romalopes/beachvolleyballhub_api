class AccountBlockPolicy < ApplicationPolicy
  def create?
    user.present? && account.present? && !record.persisted? &&
      record.blocker_account == account &&
      record.blocked_account_id != account.id &&
      !account.blocked?(record.blocked_account)
  end

  def index?
    user.present?
  end

  def destroy?
    user.present? && record.blocker_account == account
  end

  class Scope
    attr_reader :user, :scope

    def initialize(user, scope)
      @user = user
      @scope = scope
    end

    def resolve
      return scope.none unless user&.account

      scope.where(blocker_account_id: user.account.id)
    end
  end
end