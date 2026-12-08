module FriendshipPayloads
  extend ActiveSupport::Concern

  private

  def friendship_payload(friendship, viewer: Current.user&.account)
    other = friendship.other_account_for(viewer)
    base = {
      id: friendship.id,
      status: friendship.status,
      requested_at: friendship.created_at,
      responded_at: friendship.responded_at,
      ended_at: friendship.ended_at,
      requester: account_summary(friendship.requester_account),
      recipient: account_summary(friendship.recipient_account),
      metadata: friendship.metadata
    }

    if viewer
      base[:viewer_is_requester] = (friendship.requester_account_id == viewer.id)
      base[:viewer_is_recipient] = (friendship.recipient_account_id == viewer.id)
    end

    base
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