class CreateCountries < ActiveRecord::Migration[8.1]
  def change
    create_table :countries do |t|
      t.string :name, null: false
      t.string :code, limit: 2, null: false
      t.string :continent, null: false
      t.string :flag_emoji
      t.boolean :is_bvb_country, default: false, null: false

      t.timestamps
    end

    add_index :countries, :code, unique: true
    add_index :countries, :name, unique: true
    add_index :countries, :is_bvb_country

    # ISO 3166-1 alpha-2 code format check
    add_check_constraint :countries, "code ~ '^[A-Z]{2}$'", name: "countries_code_iso_alpha_2"
  end
end
