# Creates a follow relationship (immediate, no approval required).
module AccountFollows
  class Create
    include InvalidRecord

    def initialize(follower:, followed:)
      @follower = follower
      @followed = followed
    end

    def call
      validate!
      follow = AccountFollow.create!(
        follower_account: follower,
        followed_account: followed
      )

      # Notify followed account (after transaction commits)
      Notifications::WorkflowEvents.account_followed(follow)

      follow
    end

    private

    attr_reader :follower, :followed

    def validate!
      raise_invalid!(AccountFollow.new, "Cannot follow yourself") if follower == followed
      raise_invalid!(AccountFollow.new, "Blocked") if AccountBlock.blocked_between?(follower, followed)
      raise_invalid!(AccountFollow.new, "Already following") if follower.following?(followed)
    end
  end
end