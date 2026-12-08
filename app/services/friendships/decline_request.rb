# Declines a pending friend request. Only the recipient may decline.
#
# Sets status to "declined" and records responded_at, which starts the 30-day
# cooldown for the requester (see Friendship.request_allowed?).
module Friendships
  class DeclineRequest
    include InvalidRecord

    def initialize(friendship, actor:)
      @friendship = friendship
      @actor = actor
    end

    def call
      validate!
      decline!
      @friendship
    end

    private

    attr_reader :friendship, :actor

    def validate!
      raise_invalid!(friendship, "Only the recipient can decline this request") \
        unless friendship.recipient_account_id == actor&.id
      raise_invalid!(friendship, "This request is no longer pending") \
        unless friendship.pending?
    end

    def decline!
      friendship.update!(
        status: "declined",
        responded_at: Time.current
      )
    end
  end
end