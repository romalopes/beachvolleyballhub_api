class AddRepresentedCountryToOrganisations < ActiveRecord::Migration[8.1]
  def change
    # Add FK column (nullable for transition period)
    add_reference :organisations, :represented_country, foreign_key: { to_table: :countries }, null: true

    # Data migration: link existing represented_country_code to Country records
    reversible do |dir|
      dir.up do
        execute <<~SQL.squish
          UPDATE organisations o
          SET represented_country_id = c.id
          FROM countries c
          WHERE o.represented_country_code = c.code
            AND o.represented_country_code IS NOT NULL
        SQL
      end
    end

    # Keep represented_country_code for backward compat during transition
    # (remove in follow-up migration after verification)
  end
end
