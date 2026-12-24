require "test_helper"

# Domain rules for private one-to-one conversations (IDENTITY-291).
class ConversationTest < ActiveSupport::TestCase
  setup do
    @alice = create_account!(first_name: "Alice")
    @bruno = create_account!(first_name: "Bruno")
  end

  test "find_or_create_between! stores the canonical unordered pair" do
    conversation = Conversation.find_or_create_between!(@alice, @bruno)

    assert_equal [ @alice.id, @bruno.id ].min, conversation.account_a_id
    assert_equal [ @alice.id, @bruno.id ].max, conversation.account_b_id
  end

  test "find_or_create_between! is idempotent regardless of argument order" do
    first = Conversation.find_or_create_between!(@alice, @bruno)
    second = Conversation.find_or_create_between!(@bruno, @alice)

    assert_equal first.id, second.id
    assert_equal 1, Conversation.where.not(id: conversations(:alice_bruno).id).count
  end

  test "resolves a lost insert race by re-reading the winner" do
    existing = Conversation.find_or_create_between!(@alice, @bruno)

    # Simulate the concurrent loser: its SELECT found nothing, its INSERT hit
    # the canonical-pair unique index, and the method must return the winner's
    # row rather than raise.
    losing_insert = ->(*) { raise ActiveRecord::RecordNotUnique.new("duplicate key value violates unique constraint", nil) }
    resolved_id = stub_singleton_method(Conversation, :create!, losing_insert) {
      Conversation.find_or_create_between!(@alice, @bruno).id
    }

    assert_equal existing.id, resolved_id
  end

  test "a conversation cannot pair an account with itself" do
    conversation = Conversation.new(account_a_id: @alice.id, account_b_id: @alice.id)

    assert_not conversation.valid?
    assert_includes conversation.errors[:account_b_id], "cannot be the same as account_a_id"
  end

  test "the database rejects a second one-to-one conversation for the same pair" do
    Conversation.find_or_create_between!(@alice, @bruno)

    assert_raises(ActiveRecord::RecordNotUnique) do
      Conversation.create!(account_a_id: @alice.id, account_b_id: @bruno.id)
    end
  end

  test "participant_for and other_participant_for resolve each side" do
    conversation = Conversation.find_or_create_between!(@alice, @bruno)
    ConversationParticipant.create!(conversation: conversation, account: @alice)
    ConversationParticipant.create!(conversation: conversation, account: @bruno)

    assert_equal @bruno.id, conversation.participant_for(@bruno).account_id
    assert conversation.includes_participant?(@bruno)
    assert_not conversation.includes_participant?(@carol = create_account!(first_name: "Carol"))

    assert_equal @bruno.id, conversation.other_participant_for(@alice).id
    assert_equal @alice.id, conversation.other_participant_for(@bruno).id
  end

  test "mark_read_for! records the read position on the participant row" do
    conversation = Conversation.find_or_create_between!(@alice, @bruno)
    ConversationParticipant.create!(conversation: conversation, account: @bruno)

    freeze_time do
      conversation.mark_read_for!(@bruno)
      assert_in_delta Time.current.to_f, conversation.participant_for(@bruno).last_read_at.to_f, 1.0
    end
  end

  test "mark_read_for! does not move the read position backwards" do
    conversation = Conversation.find_or_create_between!(@alice, @bruno)
    participant = ConversationParticipant.create!(conversation: conversation, account: @bruno, last_read_at: 1.hour.from_now)

    conversation.mark_read_for!(@bruno)
    assert_equal 1.hour.from_now.change(usec: 0).to_i, participant.reload.last_read_at.change(usec: 0).to_i
  end

  test "ordered_for_inbox puts the most recently active conversation first" do
    older = Conversation.find_or_create_between!(@alice, @bruno)
    carol = create_account!(first_name: "Carol")
    newer = Conversation.find_or_create_between!(@alice, carol)
    [ @alice, @bruno ].each { |account| ConversationParticipant.create!(conversation: older, account: account) }
    [ @alice, carol ].each { |account| ConversationParticipant.create!(conversation: newer, account: account) }
    newer.update!(last_message_at: 1.minute.ago)
    older.update!(last_message_at: 1.hour.ago)

    assert_equal [ newer.id, older.id ], @alice.conversations.merge(Conversation.ordered_for_inbox).map(&:id)
  end
end
