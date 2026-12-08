# Unsilences a previously silenced follower.
module AccountFollows
  class Unsilence
    include InvalidRecord

    def initialize(followed:, follower:)
      @followed = followed
      @follower = follower
    end

    def call
      follow = @followed.follower_relationships.find_by!(follower_account: @follower)
      follow.unsilence!
      follow
    end

    private

    attr_reader :followed, :follower
  end
end