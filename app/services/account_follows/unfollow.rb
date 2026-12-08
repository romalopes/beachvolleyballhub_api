# Unfollows (deletes the follow relationship). Either party can remove it
# by deleting the row, but the endpoint only allows the follower to unfollow.
module AccountFollows
  class Unfollow
    include InvalidRecord

    def initialize(follower:, followed:)
      @follower = follower
      @followed = followed
    end

    def call
      follow = @follower.following_relationships.find_by!(followed_account: @followed)
      follow.destroy!
      true
    end

    private

    attr_reader :follower, :followed
  end
end