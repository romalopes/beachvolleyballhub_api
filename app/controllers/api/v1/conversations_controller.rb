module Api
  module V1
    # Private one-to-one conversations (IDENTITY-291 Phase 1).
    #
    # Every read is scoped through the signed-in account: the index lists only
    # conversations the caller participates in, and a conversation id the caller
    # does not belong to is a 404 — the same "hidden record looks like a missing
    # record" contract the rest of the API uses. Writes go through the domain
    # services (Conversations::Start), which enforce the block rules; the sender
    # identity always comes from the session, never from the request body.
    class ConversationsController < ApplicationController
      include Pagination
      include ConversationPayloads

      before_action :require_authentication
      before_action :set_conversation, only: %i[show mark_read]

      # GET /api/v1/conversations
      #
      # The inbox. Ordered by last activity; each row carries the other
      # participant's identity, the last visible message preview, and this
      # account's unread count, computed in bulk so a page costs a handful of
      # queries rather than one per conversation.
      def index
        conversations = current_account.conversations.merge(Conversation.ordered_for_inbox)
        records, meta = paginate(conversations)

        conversation_ids = records.map(&:id)
        render json: {
          data: records.map { |conversation| inbox_row(conversation) },
          meta: meta
        }
      end

      # POST /api/v1/conversations
      #
      # Starts or resumes the one-to-one conversation with another account.
      # Body: { recipient_account_id: 123 }. Idempotent: an existing pair returns
      # the same conversation (200) rather than a duplicate (201).
      def create
        recipient = Account.find_by(id: params[:recipient_account_id])
        return render json: { errors: [ "Account not found" ] }, status: :not_found unless recipient

        conversation = Conversations::Start.new(initiator: current_account, recipient: recipient).call

        if conversation.previously_new_record?
          render json: { conversation: conversation_payload(conversation) }, status: :created
        else
          render json: { conversation: conversation_payload(conversation) }
        end
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # GET /api/v1/conversations/:id
      def show
        render json: { conversation: conversation_payload(@conversation) }
      end

      # GET /api/v1/conversations/by_slug/:slug
      #
      # Finds the conversation between the current account and the account
      # identified by the given slug — the SAME slug the public profile page
      # resolves (`Account.find_by(slug:)`), so /messages/{slug} and
      # /profiles/{slug} always name the same person. Used for deep-linking to
      # a conversation via the other participant's slug.
      def show_by_slug
        other_account = Account.find_by(slug: params[:slug])
        return render json: { error: "Account not found" }, status: :not_found unless other_account

        # Intersect the caller's conversations (through their participant rows)
        # with the other account's participant rows — a plain join here would
        # collide with the through-association alias and filter both sides onto
        # one row, matching nothing.
        conversation = current_account.conversations
                                     .where(id: other_account.conversation_participants.select(:conversation_id))
                                     .first

        return render json: { error: "Conversation not found" }, status: :not_found unless conversation

        render json: { conversation: conversation_payload(conversation) }
      end

      # GET /api/v1/conversations/unread_total
      #
      # A single COUNT for the navigation badge across every conversation the
      # caller participates in. `private, no-store` keeps shared caches from
      # ever storing one account's count for another.
      def unread_total
        response.headers["Cache-Control"] = "private, no-store"
        render json: { unread_total: Message.unread_count_for(current_account) }
      end

      # PATCH /api/v1/conversations/:id/mark_read
      def mark_read
        @conversation.mark_read_for!(current_account)
        render json: { conversation: conversation_payload(@conversation.reload) }
      end

      private

      def current_account
        Current.user.account || raise(ActiveRecord::RecordNotFound)
      end

      # Scoped to the caller's participation: another pair's conversation id is
      # not found rather than forbidden, so its existence is not disclosed.
      def set_conversation
        @conversation = current_account.conversations.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Conversation not found" }, status: :not_found
      end

      # One inbox row. The unread count is `visible messages from the other side
      # newer than this account's read mark`; a conversation never read counts
      # everything since `-infinity`. The preview is the newest visible message
      # from either side.
      def inbox_row(conversation)
        participant = conversation.participant_for(current_account)
        other = conversation.other_participant_for(current_account)
        last_message = Message.visible
                              .where(conversation_id: conversation.id)
                              .order(created_at: :desc, id: :desc).first

        conversation_payload(conversation).merge(
          unread_count: unread_count_for(conversation, participant),
          last_message: last_message && {
            id: last_message.id,
            body: last_message.body,
            sender_id: last_message.sender_id,
            created_at: last_message.created_at
          },
          other_participant: other && account_summary(other, current_account)
        )
      end

      def unread_count_for(conversation, participant)
        scope = Message.visible
                       .where(conversation_id: conversation.id)
                       .where.not(sender_id: current_account.id)
        scope = scope.where("messages.created_at > ?", participant.last_read_at) if participant&.last_read_at
        scope.count
      end
    end
  end
end
