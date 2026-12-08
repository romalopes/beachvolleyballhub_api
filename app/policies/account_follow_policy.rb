class AccountFollowPolicy < ApplicationPolicy
  def create?
    user.present? && account.present? && !record.persisted? &&
      record.follower_account == account &&
      account.can_follow?(record.followed_account)
  end

  def index?
    user.present?
  end

  def followers?
    user.present?
  end

  def following?
    user.present?
  end

  def destroy?
    user.present? && (record.follower_account == account || record.followed_account == account)
  end

  def silence?
    user.present? && record.followed_account == account
  end

  def unsilence?
    user.present? && record.followed_account == account
  end

  class Scope
    attr_reader :user, :scope

    def initialize(user, scope)
      @user = user
      @scope = scope
    end

    def resolve
      return scope.none unless user&.account

      # By default, scope to the current account's following relationships
      scope.where(follower_account_id: user.account.id)
    end
  end
end