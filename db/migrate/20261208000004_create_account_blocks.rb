# Account blocks (IDENTITY-277): a directional stored relationship with mutual
# effects. When A blocks B, a single row (blocker: A, blocked: B) exists, but
# every social check treats the pair as blocked in both directions (see
# AccountBlock.blocked_between?). Blocking also performs transactional cleanup
# of friendships/follows (Accounts::Block service); this table only records the
# block itself. Unblocking deletes the row and never restores prior history.
class CreateAccountBlocks < ActiveRecord::Migration[8.1]
  def change
    create_table :account_blocks do |t|
      t.references :blocker_account, null: false, foreign_key: { to_table: :accounts }, index: false
      t.references :blocked_account, null: false, foreign_key: { to_table: :accounts }, index: false
      t.timestamps
    end

    add_index :account_blocks,
              [:blocker_account_id, :blocked_account_id],
              unique: true,
              name: "index_account_blocks_on_blocker_and_blocked"

    # Reverse lookups ("who has blocked me" checks).
    add_index :account_blocks, :blocked_account_id,
              name: "index_account_blocks_on_blocked_account_id"

    add_check_constraint :account_blocks,
                         "blocker_account_id <> blocked_account_id",
                         name: "account_blocks_no_self_block"
  end
end
