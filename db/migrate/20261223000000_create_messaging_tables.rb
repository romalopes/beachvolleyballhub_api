# Messaging domain (IDENTITY-291): private one-to-one conversations and
# owner-published group announcements.
#
# Tables introduced:
#   * conversations               — a private 1:1 conversation between two Accounts
#   * conversation_participants   — per-participant state (read marks, archive, mute)
#   * messages                    — text messages inside a conversation
#   * group_announcements         — text announcements an owner publishes to a Group
#
# Explicitly NOT here: attachments (no ActiveStorage tables/columns) and
# member-to-member group chat (Phase 7 of the plan). `conversations` keeps a
# canonical unordered participant pair (account_a_id <= account_b_id, mirroring
# `friendships`) so a duplicate one-to-one conversation is a unique-index
# violation rather than an application race; the pair columns are nullable so a
# future group conversation (3+ participants) can leave them NULL without
# tripping the partial index.
class CreateMessagingTables < ActiveRecord::Migration[8.1]
  def change
    create_table :conversations do |t|
      t.datetime :last_message_at, null: false, default: -> { "CURRENT_TIMESTAMP" }
      t.bigint :account_a_id
      t.bigint :account_b_id
      t.timestamps
    end

    add_index :conversations, :last_message_at, name: "index_conversations_on_last_message_at"
    add_index :conversations, :account_a_id, name: "index_conversations_on_account_a_id"
    add_index :conversations, :account_b_id, name: "index_conversations_on_account_b_id"
    # The duplicate-prevention constraint: at most one one-to-one conversation
    # per unordered account pair. Applies only when the pair is present (1:1);
    # group conversations would carry a NULL pair and are unaffected.
    add_index :conversations, [:account_a_id, :account_b_id],
              unique: true,
              where: "account_a_id IS NOT NULL AND account_b_id IS NOT NULL",
              name: "index_conversations_on_canonical_participant_pair"
    add_foreign_key :conversations, :accounts, column: :account_a_id
    add_foreign_key :conversations, :accounts, column: :account_b_id
    add_check_constraint :conversations, "account_a_id < account_b_id",
                         name: "conversations_account_a_is_least"

    create_table :conversation_participants do |t|
      t.references :conversation, null: false, foreign_key: true, index: false
      t.references :account, null: false, foreign_key: true, index: false
      t.datetime :last_read_at
      t.datetime :archived_at
      t.datetime :muted_at
      t.timestamps
    end

    # One participation row per account per conversation.
    add_index :conversation_participants, [:conversation_id, :account_id],
              unique: true, name: "index_conversation_participants_on_conversation_and_account"
    # Inbox lookups are account-first.
    add_index :conversation_participants, [:account_id, :last_read_at],
              name: "index_conversation_participants_on_account_and_last_read"

    create_table :messages do |t|
      t.references :conversation, null: false, foreign_key: true, index: false
      t.references :sender, null: false, foreign_key: { to_table: :accounts }, index: false
      t.text :body, null: false
      t.datetime :edited_at
      t.datetime :deleted_at
      t.timestamps
    end

    # Stable pagination: ordered by created_at then id.
    add_index :messages, [:conversation_id, :created_at], name: "index_messages_on_conversation_and_created_at"
    add_index :messages, :sender_id, name: "index_messages_on_sender_id"
    add_check_constraint :messages, "char_length(body) <= 4000", name: "messages_body_length_limit"

    create_table :group_announcements do |t|
      t.references :group, null: false, foreign_key: true, index: false
      t.references :author, null: false, foreign_key: { to_table: :accounts }, index: false
      t.text :body, null: false
      t.datetime :edited_at
      t.datetime :deleted_at
      t.timestamps
    end

    add_index :group_announcements, [:group_id, :created_at], name: "index_group_announcements_on_group_and_created_at"
    add_index :group_announcements, :author_id, name: "index_group_announcements_on_author_id"
    add_check_constraint :group_announcements, "char_length(body) <= 4000", name: "group_announcements_body_length_limit"
  end
end
