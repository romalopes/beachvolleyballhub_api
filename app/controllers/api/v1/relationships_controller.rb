module Api
  module V1
    # Viewer-specific relationship state between the current account and a target account.
    # Returns the fields needed for the public profile header and social actions.
    # Cached as private, no-store to prevent cross-account cache pollution.
    class RelationshipsController < ApplicationController
      include FriendshipPayloads

      before_action :require_authentication

      # GET /api/v1/accounts/:account_id/relationship
      def show
        target = Account.find_by(id: params[:account_id])
        return render json: { error: "Account not found" }, status: :not_found unless target

        viewer = current_account
        friendship = Friendship.active_between(viewer, target).first

        payload = {
          is_following: viewer.following?(target),
          is_followed_by: viewer.followed_by?(target),
          is_friend: viewer.friend_of?(target),
          friendship_status: friendship&.status,
          pending_friendship: friendship&.pending? ? {
            id: friendship.id,
            direction: (friendship.requester_account_id == viewer.id ? "sent" : "received")
          } : nil,
          is_blocked: viewer.blocked?(target),
          has_blocked_viewer: viewer.blocked_by?(target),
          can_send_friend_request: viewer.can_request_friendship_with?(target),
          friendship_cooldown_until: friendship_cooldown_until(viewer, target)
        }

        response.headers["Cache-Control"] = "private, no-store"
        response.headers["Vary"] = "Authorization"
        render json: { relationship: payload }
      end

      private

      def current_account
        Current.user.account || raise(ActiveRecord::RecordNotFound)
      end

      def friendship_cooldown_until(viewer, target)
        last_decline = Friendship.latest_decline_sent_by(viewer, target)
        return nil unless last_decline&.responded_at

        cooldown_until = last_decline.responded_at + Friendship::DECLINE_COOLDOWN
        cooldown_until > Time.current ? cooldown_until : nil
      end
    end
  end
end