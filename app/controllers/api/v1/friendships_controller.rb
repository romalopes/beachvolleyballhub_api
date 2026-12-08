module Api
  module V1
    # Friendship management: send, accept, decline, cancel, end, list.
    class FriendshipsController < ApplicationController
      include Pagination
      include FriendshipPayloads

      before_action :require_authentication
      before_action :set_friendship, only: %i[accept decline cancel destroy]

      # POST /api/v1/friendships
      # Send a friend request. Body: { recipient_account_id: 123 }
      def create
        recipient = Account.find_by(id: params[:recipient_account_id])
        return render json: { errors: ["Recipient account not found"] }, status: :not_found unless recipient

        friendship = Friendships::CreateRequest.new(requester: current_account, recipient:).call

        render json: { friendship: friendship_payload(friendship) }, status: :created
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # GET /api/v1/friendships
      # List accepted friendships for the current account
      def index
        scope = policy_scope(Friendship)
        friendships, meta = paginate(scope)
        render json: { data: friendships.map { |f| friendship_payload(f) }, meta: meta }
      end

      # POST /api/v1/friendships/:id/accept
      def accept
        friendship = Friendships::AcceptRequest.new(@friendship, actor: current_account).call
        render json: { friendship: friendship_payload(friendship) }
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # POST /api/v1/friendships/:id/decline
      def decline
        friendship = Friendships::DeclineRequest.new(@friendship, actor: current_account).call
        render json: { friendship: friendship_payload(friendship) }
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # POST /api/v1/friendships/:id/cancel
      def cancel
        friendship = Friendships::CancelRequest.new(@friendship, actor: current_account).call
        render json: { friendship: friendship_payload(friendship) }
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # DELETE /api/v1/friendships/:id
      # End an accepted friendship
      def destroy
        friendship = Friendships::EndFriendship.new(@friendship, actor: current_account).call
        render json: { friendship: friendship_payload(friendship) }
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      private

      def current_account
        Current.user.account || raise(ActiveRecord::RecordNotFound)
      end

      def set_friendship
        @friendship = case action_name
        when "accept", "decline"
          # Only the recipient can accept/decline a pending request
          current_account.received_friendships.pending.find(params[:id])
        when "cancel"
          # Only the requester can cancel a pending request
          current_account.sent_friendships.pending.find(params[:id])
        when "destroy"
          # Either friend can end an accepted friendship
          policy_scope(Friendship).find(params[:id])
        end
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Friendship not found" }, status: :not_found
      end
    end
  end
end