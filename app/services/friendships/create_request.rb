# Creates a friend request (pending friendship) from `requester` to `recipient`.
#
# Enforces the product rules:
# - No self-friendship
# - No block in either direction
# - No active relationship (pending/accepted) in either direction
# - 30-day cooldown after a declined request from this requester to this recipient
#   (cancelling does NOT trigger the cooldown)
# - Concurrency-safe: the canonical-pair partial unique index wins races;
#   we retry once on RecordNotUnique (pattern from AccountLocations::Replacer).
module Friendships
  class CreateRequest
    include InvalidRecord
    MAX_RETRIES = 2

    def initialize(requester:, recipient:)
      @requester = requester
      @recipient = recipient
    end

    def call
      validate!

      retries = 0
      loop do
        begin
          return create_friendship
        rescue ActiveRecord::RecordNotUnique => e
          raise e unless unique_violation_on_active_pair?(e) && retries < MAX_RETRIES

          retries += 1
          # Another concurrent request created a row; reload and retry
          next
        end
      end
    end

    private

    attr_reader :requester, :recipient

    def validate!
      raise_invalid!(Friendship.new, "Cannot send a friend request to yourself") if requester == recipient
      raise_invalid!(Friendship.new, "Blocked") if AccountBlock.blocked_between?(requester, recipient)
      raise_invalid!(Friendship.new, "An active friendship or request already exists") \
        if Friendship.active_between(requester, recipient).exists?
      raise_invalid!(Friendship.new, "You must wait before sending another request") \
        unless Friendship.request_allowed?(requester:, recipient:)
    end

    def create_friendship
      friendship = Friendship.create!(
        requester_account: requester,
        recipient_account: recipient,
        status: "pending",
        metadata: {}
      )

      # Notify recipient of the new friend request (after transaction commits)
      Notifications::WorkflowEvents.friendship_requested(friendship)

      friendship
    end

    def unique_violation_on_active_pair?(error)
      error.message.include?("index_friendships_active_pair")
    end
  end
end