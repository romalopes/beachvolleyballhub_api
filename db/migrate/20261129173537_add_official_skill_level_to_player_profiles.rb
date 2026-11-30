class AddOfficialSkillLevelToPlayerProfiles < ActiveRecord::Migration[8.1]
  def change
    add_column :player_profiles, :official_skill_level, :string
    add_column :player_profiles, :official_skill_level_score, :integer
    add_column :player_profiles, :official_skill_level_source_type, :string
    add_column :player_profiles, :official_skill_level_source_id, :bigint
    add_column :player_profiles, :official_skill_level_calculated_at, :datetime

    # Index for querying by source type and ID (for finding profiles by source)
    add_index :player_profiles, [:official_skill_level_source_type, :official_skill_level_source_id],
              name: :index_player_profiles_on_official_skill_source
    # Index for finding players by their official skill level
    add_index :player_profiles, :official_skill_level
  end
end
