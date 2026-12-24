require "test_helper"

# Conversations::Start (IDENTITY-291 Phase 1): block rules, self-guard, and the
# duplicate-prevention contract.
module Conversations
  class StartTest < ActiveSupport::TestCase
    setup do
      @alice = create_account!(first_name: "Alice")
      @bruno = create_account!(first_name: "Bruno")
      # Create an accepted friendship so they can message each other
      Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "accepted", responded_at: Time.current)
    end

    test "creates the conversation and both participant rows" do
      conversation = Conversations::Start.new(initiator: @alice, recipient: @bruno).call

      assert conversation.persisted?
      assert conversation.includes_participant?(@alice)
      assert conversation.includes_participant?(@bruno)
    end

    test "resuming an existing conversation keeps its read state" do
      conversation = Conversations::Start.new(initiator: @alice, recipient: @bruno).call
      conversation.mark_read_for!(@bruno)

      resumed = Conversations::Start.new(initiator: @bruno, recipient: @alice).call

      assert_equal conversation.id, resumed.id
      assert resumed.participant_for(@bruno).last_read_at.present?
    end

    test "cannot start a conversation with yourself" do
      error = assert_raises(ActiveRecord::RecordInvalid) do
        Conversations::Start.new(initiator: @alice, recipient: @alice).call
      end

      assert_includes error.message, "Cannot start a conversation with yourself"
    end

    test "cannot start a conversation with a missing recipient" do
      error = assert_raises(ActiveRecord::RecordInvalid) do
        Conversations::Start.new(initiator: @alice, recipient: nil).call
      end

      assert_includes error.message, "Recipient account could not be found"
    end

    test "cannot start a conversation without an accepted friendship" do
      carol = create_account!(first_name: "Carol")
      # No friendship between alice and carol

      error = assert_raises(ActiveRecord::RecordInvalid) do
        Conversations::Start.new(initiator: @alice, recipient: carol).call
      end

      assert_includes error.message, "You can only message your friends"
    end

    test "a block in either direction prevents the conversation" do
      AccountBlock.create!(blocker_account: @bruno, blocked_account: @alice)

      error = assert_raises(ActiveRecord::RecordInvalid) do
        Conversations::Start.new(initiator: @alice, recipient: @bruno).call
      end

      assert_includes error.message, "You cannot message this account"
      assert_equal 0, Conversation.where.not(id: conversations(:alice_bruno).id).count
    end

    test "a lost insert race resolves to the existing conversation" do
      existing = Conversations::Start.new(initiator: @alice, recipient: @bruno).call

      # Simulate the concurrent loser losing the INSERT race on the canonical
      # pair index: the service must return the winner's conversation.
      losing_insert = ->(*) { raise ActiveRecord::RecordNotUnique.new("duplicate key value violates unique constraint", nil) }

      resumed = stub_singleton_method(Conversation, :create!, losing_insert) do
        Conversations::Start.new(initiator: @bruno, recipient: @alice).call
      end

      assert_equal existing.id, resumed.id
      assert_equal 1, Conversation.where.not(id: conversations(:alice_bruno).id).count
    end
  end
end
