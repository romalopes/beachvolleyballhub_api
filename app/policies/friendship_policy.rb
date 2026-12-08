class FriendshipPolicy < ApplicationPolicy
  def create?
    user.present? && record.is_a?(Friendship) && record.requester_account == account
  end

  def index?
    user.present?
  end

  def received?
    user.present?
  end

  def sent?
    user.present?
  end

  def accept?
    user.present? && record.recipient_account == account
  end

  def decline?
    user.present? && record.recipient_account == account
  end

  def cancel?
    user.present? && record.requester_account == account
  end

  def destroy?
    user.present? && record.accepted? && record.involves?(account)
  end

  class Scope
    attr_reader :user, :scope

    def initialize(user, scope)
      @user = user
      @scope = scope
    end

    def resolve
      # Only accepted friendships for the index endpoint
      return scope.none unless user&.account

      scope.accepted.where(requester_account_id: user.account.id)
        .or(scope.accepted.where(recipient_account_id: user.account.id))
    end
  end
end