class AddCountryToLocations < ActiveRecord::Migration[8.1]
  def change
    # Add FK column (nullable for transition period)
    add_reference :locations, :country, foreign_key: { to_table: :countries }, null: true

    # Data migration: link existing country_code to Country records
    reversible do |dir|
      dir.up do
        execute <<~SQL.squish
          UPDATE locations l
          SET country_id = c.id
          FROM countries c
          WHERE l.country_code = c.code
            AND l.country_code IS NOT NULL
        SQL
      end
    end

    # Keep country_code for backward compat during transition
    # (remove in follow-up migration after verification)
  end
end
