class AccountLocationPolicy < ApplicationPolicy
  # Owner can see/manage all their own assignments regardless of visibility
  def index?
    user&.account.present?
  end

  def show?
    account_owner?
  end

  def create?
    user&.account.present?
  end

  def update?
    account_owner?
  end

  def destroy?
    account_owner?
  end

  class Scope
    attr_reader :user, :scope

    def initialize(user, scope)
      @user = user
      @scope = scope
    end

    def resolve
      # Owner sees all their own assignments (active + history)
      return scope.where(account: user.account) if user.account

      scope.none
    end
  end

  private

  def account_owner?
    record.respond_to?(:account) && user&.account == record.account
  end
end