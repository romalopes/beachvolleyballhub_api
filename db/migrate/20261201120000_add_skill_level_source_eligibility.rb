class AddSkillLevelSourceEligibility < ActiveRecord::Migration[8.1]
  def change
    add_column :assessment_sessions, :eligible_for_skill_level_calculation, :boolean, default: false, null: false
    add_column :ranking_consolidations, :eligible_for_skill_level_calculation, :boolean, default: false, null: false
  end
end