module AccountFollowPayloads
  extend ActiveSupport::Concern

  private

  def account_follow_payload(follow, viewer: Current.user&.account)
    {
      id: follow.id,
      follower: account_summary(follow.follower_account, viewer),
      followed: account_summary(follow.followed_account, viewer),
      silenced_at: follow.silenced_at,
      created_at: follow.created_at,
      viewer_is_follower: viewer && follow.follower_account_id == viewer.id,
      viewer_is_followed: viewer && follow.followed_account_id == viewer.id
    }
  end

  def account_summary(account, viewer = nil)
    profile = account.account_profile
    {
      id: account.id,
      slug: account.slug,
      display_name: profile&.display_name.presence || account.full_name,
      avatar_url: profile&.avatar&.attached? ? profile.profile_image_endpoint(:avatar, viewer) : nil
    }
  end
end
