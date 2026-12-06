class CreateAccountLocations < ActiveRecord::Migration[8.1]
  def change
    create_table :account_locations do |t|
      t.references :account, null: false, foreign_key: true, index: true
      t.references :location, null: false, foreign_key: true, index: true
      t.string :role, null: false
      t.string :visibility, null: false, default: "private"
      t.timestamptz :ended_at
      t.timestamps
    end

    # Only one active assignment per account and role
    add_index :account_locations,
              [:account_id, :role],
              unique: true,
              where: "ended_at IS NULL",
              name: "index_account_locations_active_per_role"

    # Role and visibility constraints
    add_check_constraint :account_locations,
                         "role IN ('origin', 'base', 'current')",
                         name: "account_locations_role_check"
    add_check_constraint :account_locations,
                         "visibility IN ('public', 'friends', 'private')",
                         name: "account_locations_visibility_check"
  end
end
