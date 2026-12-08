module AccountFollowPayloads
  extend ActiveSupport::Concern

  private

  def account_follow_payload(follow, viewer: Current.user&.account)
    {
      id: follow.id,
      follower: account_summary(follow.follower_account),
      followed: account_summary(follow.followed_account),
      silenced_at: follow.silenced_at,
      created_at: follow.created_at,
      viewer_is_follower: viewer && follow.follower_account_id == viewer.id,
      viewer_is_followed: viewer && follow.followed_account_id == viewer.id
    }
  end

  def account_summary(account)
    {
      id: account.id,
      slug: account.slug,
      display_name: account.account_profile&.display_name.presence || account.full_name,
      avatar_url: account.account_profile&.avatar&.attached? ? url_for(account.account_profile.avatar.variant(:thumb)) : nil
    }
  end
end