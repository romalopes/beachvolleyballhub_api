module Api
  module V1
    # Friendship requests (pending) — separate endpoints for received/sent.
    class FriendshipRequestsController < ApplicationController
      include Pagination
      include FriendshipPayloads

      before_action :require_authentication

      # GET /api/v1/friendship_requests/received
      def received
        scope = current_account.received_friendships.pending.by_recency
        requests, meta = paginate(scope)
        render json: { data: requests.map { |f| friendship_payload(f) }, meta: meta }
      end

      # GET /api/v1/friendship_requests/sent
      def sent
        scope = current_account.sent_friendships.pending.by_recency
        requests, meta = paginate(scope)
        render json: { data: requests.map { |f| friendship_payload(f) }, meta: meta }
      end

      # GET /api/v1/friendship_requests/count
      # Returns the count of pending received friend requests for badge display
      def count
        count = current_account.received_friendships.pending.count
        render json: { count: count }
      end

      private

      def current_account
        Current.user.account || raise(ActiveRecord::RecordNotFound)
      end
    end
  end
end