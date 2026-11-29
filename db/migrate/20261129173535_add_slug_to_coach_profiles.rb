class AddSlugToCoachProfiles < ActiveRecord::Migration[8.1]
  def change
    add_column :coach_profiles, :slug, :string
    add_index :coach_profiles, :slug, unique: true
  end
end
