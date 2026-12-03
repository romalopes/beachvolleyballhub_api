class AddIsPrimaryToProfiles < ActiveRecord::Migration[8.1]
  def change
    add_column :player_profiles, :is_primary, :boolean, default: false, null: false
    add_column :coach_profiles, :is_primary, :boolean, default: false, null: false

    add_index :player_profiles, :account_id,
              name: "index_player_profiles_on_account_id_is_primary",
              where: "is_primary = true",
              unique: true
    add_index :coach_profiles, :account_id,
              name: "index_coach_profiles_on_account_id_is_primary",
              where: "is_primary = true",
              unique: true

    reversible do |dir|
      dir.up do
        # Backfill: set the current derived primary (latest updated_at, id DESC) per account as is_primary = true
        execute <<~SQL.squish
          UPDATE player_profiles pp
          SET is_primary = true
          FROM (
            SELECT DISTINCT ON (account_id) id
            FROM player_profiles
            WHERE account_id IS NOT NULL AND status = 'active'
            ORDER BY account_id, updated_at DESC, id DESC
          ) sub
          WHERE pp.id = sub.id
        SQL
        execute <<~SQL.squish
          UPDATE coach_profiles cp
          SET is_primary = true
          FROM (
            SELECT DISTINCT ON (account_id) id
            FROM coach_profiles
            WHERE account_id IS NOT NULL AND status = 'active'
            ORDER BY account_id, updated_at DESC, id DESC
          ) sub
          WHERE cp.id = sub.id
        SQL
      end
      dir.down do
        execute "UPDATE player_profiles SET is_primary = false"
        execute "UPDATE coach_profiles SET is_primary = false"
      end
    end
  end
end
