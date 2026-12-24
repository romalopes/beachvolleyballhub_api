module Api
  module V1
    # Messages inside one private conversation (IDENTITY-291 Phase 1).
    #
    # The conversation is resolved through the caller's participation first, so
    # a message id or conversation id belonging to another pair is a 404, and
    # sending is only possible for participants. The message's sender is the
    # authenticated account — the endpoint never reads a sender id from the body.
    class ConversationMessagesController < ApplicationController
      include Pagination
      include ConversationPayloads

      before_action :require_authentication
      before_action :set_conversation

      # GET /api/v1/conversations/:conversation_id/messages?page=1
      #
      # Newest-first pages (the SPA anchors on the newest page and scrolls back),
      # tombstones included so deleted messages stay explicable in place.
      def index
        messages = @conversation.messages.newest_first
        records, meta = paginate(messages)

        render json: {
          data: records.map(&:as_payload),
          meta: meta
        }
      end

      # POST /api/v1/conversations/:conversation_id/messages
      #
      # Body: { body: "text" }. Returns 201 with the persisted message.
      def create
        message = Messages::Create.new(
          conversation: @conversation,
          sender: current_account,
          body: params[:body].to_s
        ).call

        render json: { message: message.as_payload }, status: :created
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      private

      def current_account
        Current.user.account || raise(ActiveRecord::RecordNotFound)
      end

      def set_conversation
        @conversation = current_account.conversations.find(params[:conversation_id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Conversation not found" }, status: :not_found
      end
    end
  end
end
