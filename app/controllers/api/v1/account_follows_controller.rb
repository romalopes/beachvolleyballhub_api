module Api
  module V1
    # Account follows: follow, unfollow, list followers/following, silence/unsilence.
    class AccountFollowsController < ApplicationController
      include Pagination
      include AccountFollowPayloads

      before_action :require_authentication
      before_action :set_follow, only: :destroy

      # POST /api/v1/account/follows
      # Follow an account. Body: { followed_account_id: 123 }
      def create
        followed = Account.find_by(id: params[:followed_account_id])
        return render json: { errors: ["Account not found"] }, status: :not_found unless followed

        follow = AccountFollows::Create.new(follower: current_account, followed:).call
        render json: { follow: account_follow_payload(follow) }, status: :created
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # DELETE /api/v1/account/follows/:id
      # Unfollow (id is the followed account id)
      def destroy
        AccountFollows::Unfollow.new(follower: current_account, followed: @follow.followed_account).call
        head :no_content
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # GET /api/v1/account/follows/followers
      # List accounts following the current account
      def followers
        scope = current_account.follower_relationships.newest_first
        follows, meta = paginate(scope)
        render json: { data: follows.map { |f| account_follow_payload(f) }, meta: meta }
      end

      # GET /api/v1/account/follows/following
      # List accounts followed by the current account
      def following
        scope = policy_scope(AccountFollow)
        follows, meta = paginate(scope)
        render json: { data: follows.map { |f| account_follow_payload(f) }, meta: meta }
      end

      # POST /api/v1/account/follows/:id/silence
      # Silence a follower's social notifications (id = follower account id)
      def silence
        follow = current_account.follower_relationships.find_by!(follower_account_id: params[:id])
        follow = AccountFollows::Silence.new(followed: current_account, follower: follow.follower_account).call
        render json: { follow: account_follow_payload(follow) }
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Follow not found" }, status: :not_found
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # POST /api/v1/account/follows/:id/unsilence
      # Unsilence a previously silenced follower
      def unsilence
        follow = current_account.follower_relationships.find_by!(follower_account_id: params[:id])
        follow = AccountFollows::Unsilence.new(followed: current_account, follower: follow.follower_account).call
        render json: { follow: account_follow_payload(follow) }
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Follow not found" }, status: :not_found
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      private

      def current_account
        Current.user.account || raise(ActiveRecord::RecordNotFound)
      end

      def set_follow
        # :id is the followed_account_id for destroy
        @follow = current_account.following_relationships.find_by!(followed_account_id: params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Follow not found" }, status: :not_found
      end
    end
  end
end