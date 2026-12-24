module Api
  module V1
    # Editing and soft-deleting a single message (IDENTITY-291 Phase 1).
    #
    # Only the sender may edit or delete their own message — the read-shaped
    # access lives on the conversation endpoints. Deletion is a soft delete
    # (`deleted_at`): participants keep a tombstone, per the plan's lifecycle
    # recommendation that an archive/remove never silently rewrites shared
    # history for everybody else.
    class MessagesController < ApplicationController
      before_action :require_authentication
      before_action :set_message

      # PATCH /api/v1/messages/:id
      #
      # Body: { body: "new text" }. Stamps `edited_at`.
      def update
        authorize @message, :update?

        @message.update!(body: params[:body].to_s.strip, edited_at: Time.current)
        Messaging::Broadcaster.message_updated(@message)
        render json: { message: @message.reload.as_payload }
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # DELETE /api/v1/messages/:id
      def destroy
        authorize @message, :destroy?

        @message.update!(deleted_at: Time.current)
        Messaging::Broadcaster.message_updated(@message)
        render json: { message: @message.reload.as_payload }
      end

      private

      # Scoped through the caller's participation BEFORE the sender check: a
      # message in a conversation the caller does not belong to is not found —
      # existence is not disclosed to outsiders. A participant who is not the
      # sender gets the app-wide 403 from the policy.
      def set_message
        @message = Message.find(params[:id])
        participant = Current.user&.account&.id &&
                      @message.conversation.conversation_participants.exists?(account_id: Current.user.account.id)
        raise ActiveRecord::RecordNotFound unless participant
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Message not found" }, status: :not_found
      end
    end
  end
end
