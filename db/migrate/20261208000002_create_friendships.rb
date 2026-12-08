# Friendships (IDENTITY-277): a friend request between two Accounts and its
# outcome. One row per request attempt, so declined/cancelled/ended history is
# preserved — the 30-day re-request cooldown after a decline is derived from
# that history instead of a mutable flag.
#
# Direction: the requester sent the request; the recipient accepts/declines it.
# Uniqueness of the *active* relationship (pending or accepted) is enforced in
# BOTH orders by two partial unique indexes, so A→B and B→A can never be active
# at the same time and duplicates of the same direction are impossible. Rows in
# terminal statuses (declined/cancelled/ended) are excluded from the indexes,
# which is what keeps the historical record.
class CreateFriendships < ActiveRecord::Migration[8.1]
  def change
    create_table :friendships do |t|
      t.references :requester_account, null: false, foreign_key: { to_table: :accounts }, index: false
      t.references :recipient_account, null: false, foreign_key: { to_table: :accounts }, index: false
      t.string :status, null: false, default: "pending"
      # When the recipient accepted/declined, or the requester cancelled.
      t.timestamptz :responded_at
      # When an accepted friendship was ended by either friend.
      t.timestamptz :ended_at
      # Audit context for out-of-band resolutions (e.g. "reason" => "blocked"
      # when a block resolved a pending request while preserving the history).
      t.jsonb :metadata, default: {}, null: false
      t.timestamps
    end

    # The active pair may exist in only one direction. Forward + reverse partial
    # unique indexes win any race between concurrent requests in either order.
    add_index :friendships,
              [:requester_account_id, :recipient_account_id],
              unique: true,
              where: "status IN ('pending', 'accepted')",
              name: "index_friendships_pair_forward_active"
    add_index :friendships,
              [:recipient_account_id, :requester_account_id],
              unique: true,
              where: "status IN ('pending', 'accepted')",
              name: "index_friendships_pair_reverse_active"

    # List scans: sent/received requests and friendships per account.
    add_index :friendships, [:requester_account_id, :status],
              name: "index_friendships_on_requester_account_id_and_status"
    add_index :friendships, [:recipient_account_id, :status],
              name: "index_friendships_on_recipient_account_id_and_status"

    add_check_constraint :friendships,
                         "status IN ('pending', 'accepted', 'declined', 'cancelled', 'ended')",
                         name: "friendships_status_check"
    add_check_constraint :friendships,
                         "requester_account_id <> recipient_account_id",
                         name: "friendships_no_self_friendship"
  end
end
