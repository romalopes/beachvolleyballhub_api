# Cancels a sent (pending) friend request. Only the requester may cancel.
#
# Sets status to "cancelled" and records responded_at. Importantly, cancelling
# does NOT start the 30-day cooldown — only a decline does (see
# Friendship.request_allowed?).
module Friendships
  class CancelRequest
    include InvalidRecord

    def initialize(friendship, actor:)
      @friendship = friendship
      @actor = actor
    end

    def call
      validate!
      cancel!
      @friendship
    end

    private

    attr_reader :friendship, :actor

    def validate!
      raise_invalid!(friendship, "Only the requester can cancel this request") \
        unless friendship.requester_account_id == actor&.id
      raise_invalid!(friendship, "This request is no longer pending") \
        unless friendship.pending?
    end

    def cancel!
      friendship.update!(
        status: "cancelled",
        responded_at: Time.current
      )
    end
  end
end