# Fix for friendships uniqueness: replace the two directional partial unique
# indexes with a single canonical-pair partial unique index. The original
# design had two indexes on (requester, recipient) and (recipient, requester)
# which don't prevent A→B and B→A from both being active — they're different
# tuples. This migration adds canonical unordered-pair columns
# (account_a_id = LEAST, account_b_id = GREATEST), backfills them, pins them
# with check constraints, drops the old indexes, and adds the correct one.
class AddCanonicalPairToFriendships < ActiveRecord::Migration[8.1]
  def change
    # 1. Add the canonical pair columns
    add_column :friendships, :account_a_id, :bigint, null: true
    add_column :friendships, :account_b_id, :bigint, null: true

    # 2. Backfill from existing data
    reversible do |dir|
      dir.up do
        execute <<~SQL
          UPDATE friendships
          SET account_a_id = LEAST(requester_account_id, recipient_account_id),
              account_b_id = GREATEST(requester_account_id, recipient_account_id)
        SQL
      end
    end

    # 3. Now that they're populated, make them NOT NULL
    change_column_null :friendships, :account_a_id, false
    change_column_null :friendships, :account_b_id, false

    # 4. Check constraints: the canonical pair must always mirror the directional columns
    add_check_constraint :friendships,
                         "account_a_id = LEAST(requester_account_id, recipient_account_id)",
                         name: "friendships_account_a_is_least"
    add_check_constraint :friendships,
                         "account_b_id = GREATEST(requester_account_id, recipient_account_id)",
                         name: "friendships_account_b_is_greatest"

    # 5. Drop the old (incorrect) partial unique indexes
    remove_index :friendships, name: "index_friendships_pair_forward_active"
    remove_index :friendships, name: "index_friendships_pair_reverse_active"

    # 6. Add the correct partial unique index on the canonical pair
    add_index :friendships,
              [:account_a_id, :account_b_id],
              unique: true,
              where: "status IN ('pending', 'accepted')",
              name: "index_friendships_active_pair"
  end
end