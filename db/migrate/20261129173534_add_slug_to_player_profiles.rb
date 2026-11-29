class AddSlugToPlayerProfiles < ActiveRecord::Migration[8.1]
  def change
    add_column :player_profiles, :slug, :string
    add_index :player_profiles, :slug, unique: true
  end
end
