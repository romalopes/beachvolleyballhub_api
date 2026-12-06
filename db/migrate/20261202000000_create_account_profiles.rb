class CreateAccountProfiles < ActiveRecord::Migration[8.1]
  def change
    create_table :account_profiles do |t|
      t.references :account, null: false, foreign_key: true, index: { unique: true }
      t.string :display_name
      t.text :bio
      t.string :nationality
      t.string :languages
      t.integer :years_experience, default: 0
      t.string :website
      t.string :profile_visibility, null: false, default: "private"
      t.jsonb :section_visibility, null: false, default: {}
      t.timestamps
    end

    add_check_constraint :account_profiles,
      "profile_visibility IN ('public','private')", name: "account_profiles_visibility"
  end
end
