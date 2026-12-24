# Starts (or resumes) a private one-to-one conversation between two Accounts
# (IDENTITY-291 Phase 1).
#
# Product rules enforced here:
#   * no self-conversation;
#   * no conversation with an account that has blocked the caller or that the
#     caller has blocked — `AccountBlock.blocked_between?` is bidirectional;
#   * the recipient must exist;
  #   * duplicate one-to-one conversations are impossible: the canonical
  #     participant-pair unique index on conversations wins races, and the loser
  #     re-reads the winner's row rather than failing.
  #
  # Both participants get a ConversationParticipant row in the same transaction,
  # so a conversation can never exist without its two sides.
  #
  # A conversation can only be started between accounts that have an accepted
  # friendship — this enforces the friend-only messaging policy.
  module Conversations
    class Start
      include InvalidRecord

      def initialize(initiator:, recipient:)
        @initiator = initiator
        @recipient = recipient
      end

      def call
        validate!

        conversation = nil
        ActiveRecord::Base.transaction do
          conversation = Conversation.find_or_create_between!(initiator, recipient)
          ensure_participants!(conversation)
        end

        conversation
      end

      private

      attr_reader :initiator, :recipient

      def validate!
        raise_invalid!(Conversation.new, "Cannot start a conversation with yourself") if initiator == recipient
        raise_invalid!(Conversation.new, "Recipient account could not be found") if recipient.nil?
        raise_invalid!(Conversation.new, "You cannot message this account") \
          if recipient && AccountBlock.blocked_between?(initiator, recipient)
        raise_invalid!(Conversation.new, "You can only message your friends") \
          unless Friendship.accepted_between(initiator, recipient)
      end

      # Idempotent: an existing conversation resumed through this service keeps
      # its participant rows and their read/archive state.
      def ensure_participants!(conversation)
        [ initiator, recipient ].each do |account|
          ConversationParticipant.find_or_create_by!(
            conversation: conversation, account: account
          )
        end
      end
    end
  end
