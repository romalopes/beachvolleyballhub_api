# Live updates for one private conversation (IDENTITY-291 Phase 5).
#
# Subscription authorization is the security boundary: only the conversation's
# participants may stream from it, so a guessed or supplied conversation id
# from a non-participant is rejected before anything is streamed. The stream
# name derives from the conversation id and carries no user-identifying part.
#
# Delivery is best-effort by design: the persisted API remains the source of
# truth, and the SPA refetches when a socket is unavailable (plan §6.5).
class ConversationChannel < ApplicationCable::Channel
  def subscribed
    conversation = Conversation.find_by(id: params[:conversation_id])
    participant = conversation && current_user&.account &&
                  conversation.includes_participant?(current_user.account)

    # `reject` alone does not halt the method — the stream_from below must not
    # run for a rejected subscription.
    reject and return unless participant

    stream_from "conversation:#{conversation.id}"
  end
end
