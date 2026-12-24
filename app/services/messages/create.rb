# Creates a text message inside an existing conversation (IDENTITY-291 Phase 1).
#
# Rules:
#   * the sender is the authenticated account passed in — never a client value;
#   * only participants may write (the controller policy checks first; the
#     service re-checks so the rule holds however it is called);
#   * blocked pairs cannot exchange messages even inside an existing
#     conversation — a block created mid-conversation cuts both ways;
#   * the conversation's `last_message_at` moves with the newest message so the
#     inbox orders on real activity;
#   * the other participant is notified once, keyed by the message id, so a
#     replay or retry cannot duplicate the notification.
#
# Text-only: there is no attachment path here by design (plan exclusions).
module Messages
  class Create
    include InvalidRecord

    def initialize(conversation:, sender:, body:)
      @conversation = conversation
      @sender = sender
      @body = body
    end

    def call
      validate!

      message = nil
      ActiveRecord::Base.transaction do
        message = conversation.messages.create!(sender: sender, body: body.to_s.strip)
        conversation.update!(last_message_at: message.created_at)
      end

      notify!(message)
      Messaging::Broadcaster.message_created(message)

      message
    end

    private

    attr_reader :conversation, :sender, :body

    # A notification failure must never fail a send whose message already
    # persisted (plan §6.6). The in-app row can be replayed later; the error is
    # logged without the message body.
    def notify!(message)
      Notifications::WorkflowEvents.message_created(message)
    rescue StandardError => e
      Rails.logger.error("[messages] notification failed for message=#{message.id}: #{e.class}: #{e.message}")
    end

    def validate!
      raise_invalid!(Message.new, "You are not a participant of this conversation") \
        unless conversation.conversation_participants.exists?(account_id: sender.id)

      other = conversation.other_participant_for(sender)
      raise_invalid!(Message.new, "You cannot message this account") \
        if other && AccountBlock.blocked_between?(sender, other)
    end
  end
end
