# Ends an accepted friendship. Either friend may end it.
#
# Sets status to "ended" and records ended_at. The historical row is preserved
# (status never deleted). After ending, both accounts may send a new request
# immediately — there is NO cooldown after ending an accepted friendship
# (only after a decline).
module Friendships
  class EndFriendship
    include InvalidRecord

    def initialize(friendship, actor:)
      @friendship = friendship
      @actor = actor
    end

    def call
      validate!
      end!
      @friendship
    end

    private

    attr_reader :friendship, :actor

    def validate!
      raise_invalid!(friendship, "Only a friend can end this friendship") \
        unless friendship.involves?(actor)
      raise_invalid!(friendship, "This friendship is not active") \
        unless friendship.accepted?
    end

    def end!
      friendship.update!(
        status: "ended",
        ended_at: Time.current
      )
    end
  end
end