class AddNationalityToAccountProfiles < ActiveRecord::Migration[8.1]
  def change
    # Add FK column (nullable for transition period)
    add_reference :account_profiles, :nationality, foreign_key: { to_table: :countries }, null: true

    # Data migration: match existing nationality strings to Country records
    # Strategy: exact match on Country.name (case-insensitive) or Country.code
    reversible do |dir|
      dir.up do
        execute <<~SQL.squish
          UPDATE account_profiles ap
          SET nationality_id = c.id
          FROM countries c
          WHERE (ap.nationality ILIKE c.name OR ap.nationality ILIKE c.code)
            AND ap.nationality IS NOT NULL
        SQL
      end
    end

    # Keep nationality string column for backward compat during transition
    # (remove in follow-up migration after verification)
  end
end
