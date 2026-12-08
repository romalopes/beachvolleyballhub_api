# Accepts a pending friend request. Only the recipient may accept.
#
# Re-checks blocking under a row lock (with_lock) so a block added after the
# request was sent prevents acceptance.
module Friendships
  class AcceptRequest
    include InvalidRecord

    def initialize(friendship, actor:)
      @friendship = friendship
      @actor = actor
    end

    def call
      validate!
      accept!
      @friendship
    end

    private

    attr_reader :friendship, :actor

    def validate!
      raise_invalid!(friendship, "Only the recipient can accept this request") \
        unless friendship.recipient_account_id == actor&.id
      raise_invalid!(friendship, "This request is no longer pending") \
        unless friendship.pending?
      raise_invalid!(friendship, "Blocked") \
        if AccountBlock.blocked_between?(friendship.requester_account, friendship.recipient_account)
    end

    def accept!
      # Lock the row to re-check blocking atomically with the status change
      friendship.with_lock do
        raise_invalid!(friendship, "This request is no longer pending") \
          unless friendship.pending?
        raise_invalid!(friendship, "Blocked") \
          if AccountBlock.blocked_between?(friendship.requester_account, friendship.recipient_account)

        friendship.update!(
          status: "accepted",
          responded_at: Time.current
        )
      end

      # Notify requester that their request was accepted
      Notifications::WorkflowEvents.friendship_accepted(friendship)
    end
  end
end