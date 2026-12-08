# Blocks another account. Transactional cleanup:
# - Creates the block row (idempotent)
# - Ends any accepted friendship
# - Cancels any pending friend requests (in both directions, metadata: {reason: "blocked"})
# - Removes follows in both directions
# - Prevents future social interactions (enforced by policy checks on AccountBlock.blocked_between?)
module Accounts
  class Block
    include InvalidRecord

    def initialize(blocker:, blocked:)
      @blocker = blocker
      @blocked = blocked
    end

    def call
      validate!
      AccountBlock.transaction do
        create_block!
        cleanup_relationships!
      end
      true
    end

    private

    attr_reader :blocker, :blocked

    def validate!
      raise_invalid!(AccountBlock.new, "Cannot block yourself") if blocker == blocked
      raise_invalid!(AccountBlock.new, "Already blocked") if AccountBlock.blocked_between?(blocker, blocked)
    end

    def create_block!
      AccountBlock.create!(
        blocker_account: blocker,
        blocked_account: blocked
      )
    end

    def cleanup_relationships!
      # End accepted friendship (either direction)
      friendship = Friendship.active_between(blocker, blocked).accepted.first
      if friendship
        friendship.update!(
          status: "ended",
          ended_at: Time.current,
          metadata: friendship.metadata.merge(reason: "blocked")
        )
      end

      # Cancel pending requests (both directions)
      Friendship.pending_between(blocker, blocked).find_each do |f|
        f.update!(
          status: "cancelled",
          responded_at: Time.current,
          metadata: f.metadata.merge(reason: "blocked")
        )
      end

      # Remove follows in both directions
      blocker.following_relationships.where(followed_account: blocked).delete_all
      blocked.following_relationships.where(followed_account: blocker).delete_all
    end
  end
end