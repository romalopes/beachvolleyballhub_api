module Api
  module V1
    # Account blocks: block, unblock, list blocked accounts.
    class AccountBlocksController < ApplicationController
      include Pagination
      include AccountFollowPayloads  # reuses account_summary

      before_action :require_authentication
      before_action :set_block, only: :destroy

      # POST /api/v1/account/blocks
      # Block an account. Body: { blocked_account_id: 123 }
      def create
        blocked = Account.find_by(id: params[:blocked_account_id])
        return render json: { errors: ["Account not found"] }, status: :not_found unless blocked

        Accounts::Block.new(blocker: current_account, blocked:).call
        render json: { blocked: true }, status: :created
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # GET /api/v1/account/blocks
      # List accounts blocked by the current account
      def index
        scope = policy_scope(AccountBlock).order(created_at: :desc)
        blocks, meta = paginate(scope)
        render json: {
          data: blocks.map { |b| account_block_payload(b) },
          meta: meta
        }
      end

      # DELETE /api/v1/account/blocks/:id
      # Unblock an account (id = blocked account id)
      def destroy
        Accounts::Unblock.new(blocker: current_account, blocked: @block.blocked_account).call
        head :no_content
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      private

      def current_account
        Current.user.account || raise(ActiveRecord::RecordNotFound)
      end

      def set_block
        @block = current_account.blocks_sent.find_by!(blocked_account_id: params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Block not found" }, status: :not_found
      end

      def account_block_payload(block)
        {
          id: block.id,
          blocker: account_summary(block.blocker_account),
          blocked: account_summary(block.blocked_account),
          created_at: block.created_at
        }
      end
    end
  end
end