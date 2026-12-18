class RenamePlayerLevelAndAddPreferredFunction < ActiveRecord::Migration[8.1]
  # Old free-text levels -> official letter scale (B..AAAA), matching
  # SkillLevelFromScore so self-reported and official levels share a vocabulary.
  LEVEL_MAPPING = {
    "beginner" => "B",
    "intermediate" => "BB",
    "advanced" => "AA",
    "professional" => "AAA",
  }.freeze

  def up
    rename_column :player_profiles, :level, :self_reported_level
    add_column :player_profiles, :preferred_function, :string

    # Migrate legacy free-text levels onto the letter scale.
    LEVEL_MAPPING.each do |from, to|
      say "Mapping player_profiles.level #{from.inspect} -> #{to.inspect}"
      update <<-SQL.squish
        UPDATE player_profiles
        SET self_reported_level = #{quote(to)}
        WHERE self_reported_level = #{quote(from)}
      SQL
    end
  end

  def down
    remove_column :player_profiles, :preferred_function
    rename_column :player_profiles, :self_reported_level, :level
  end
end