# Silences a follower's social notifications for the followed account.
# The follower remains a follower but their social events won't generate
# notifications for the followed account.
module AccountFollows
  class Silence
    include InvalidRecord

    def initialize(followed:, follower:)
      @followed = followed
      @follower = follower
    end

    def call
      follow = @followed.follower_relationships.find_by!(follower_account: @follower)
      follow.silence!
      follow
    end

    private

    attr_reader :followed, :follower
  end
end