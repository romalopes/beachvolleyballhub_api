# Unblocks another account. Simply deletes the block row.
# Does NOT restore any previous relationships (friendships, follows, pending requests).
module Accounts
  class Unblock
    include InvalidRecord

    def initialize(blocker:, blocked:)
      @blocker = blocker
      @blocked = blocked
    end

    def call
      block = @blocker.blocks_sent.find_by!(blocked_account: @blocked)
      block.destroy!
      true
    end

    private

    attr_reader :blocker, :blocked
  end
end