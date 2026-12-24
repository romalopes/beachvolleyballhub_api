# Shared JSON shapes for the messaging feature (IDENTITY-291).
#
# Mirrors FriendshipPayloads/AccountFollowPayloads: one `account_summary` shape
# for participants/authors so the SPA renders identities with the same component
# everywhere. Message bodies are only ever serialized to participants, and a
# soft-deleted message serializes as a tombstone (no body) rather than vanishing.
module ConversationPayloads
  extend ActiveSupport::Concern

  private

  def conversation_payload(conversation, viewer: Current.user&.account)
    participant = conversation.participant_for(viewer)
    {
      id: conversation.id,
      participants: conversation.conversation_participants.includes(:account).map do |row|
        account_summary(row.account, viewer)
      end,
      other_participant: conversation.other_participant_for(viewer) &&
                         account_summary(conversation.other_participant_for(viewer), viewer),
      last_message_at: conversation.last_message_at,
      last_read_at: participant&.last_read_at,
      archived_at: participant&.archived_at,
      muted_at: participant&.muted_at,
      created_at: conversation.created_at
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
