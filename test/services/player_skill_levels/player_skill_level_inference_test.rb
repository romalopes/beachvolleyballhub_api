# frozen_string_literal: true

require "test_helper"

# Dynamically require the service using Rails.root
service_path = File.join(Rails.root, "app", "services", "player_skill_level_inference")
require service_path

class PlayerSkillLevelInferenceTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @admin_user = users(:admin)
    @organisation = organisations(:one)
    @assessment_definition = assessment_definitions(:one)
    @assessment_session = assessment_sessions(:one)
    @ranking_consolidation = ranking_consolidations(:one)
    @player_profile = player_profiles(:john_player)
    @coach_profile = coach_profiles(:one)
  end

  test "successfully infers skill level from published assessment session" do
    session = assessment_sessions(:published_with_scores)
    session.eligible_for_skill_level_calculation = true
    session.save!
    player = player_profiles(:john_player)

    result = PlayerSkillLevelInference.call(
      player_profile: player,
      source: session,
      current_user: users(:admin)
    )

    assert result.official_skill_level.present?
    assert result.official_skill_level_score.present?
    assert_equal "AssessmentSession", result.official_skill_level_source_type
    assert_equal session.id, result.official_skill_level_source_id
    assert result.official_skill_level_calculated_at.present?
  end

  test "successfully infers skill level from published ranking consolidation" do
    consolidation = @ranking_consolidation
    consolidation.eligible_for_skill_level_calculation = true
    consolidation.save!
    player = player_profiles(:john_player)

    result = PlayerSkillLevelInference.call(
      player_profile: player,
      source: consolidation,
      current_user: users(:admin)
    )

    assert result.official_skill_level.present?
    assert result.official_skill_level_score.present?
    assert_equal "RankingConsolidation", result.official_skill_level_source_type
    assert_equal consolidation.id, result.official_skill_level_source_id
    assert result.official_skill_level_calculated_at.present?
  end

  test "rejects unpublished assessment session" do
    session = assessment_sessions(:draft_session)
    player = player_profiles(:john_player)

    error = assert_raises(PlayerSkillLevelInference::Error) do
      PlayerSkillLevelInference.call(
        player_profile: player,
        source: session,
        current_user: users(:admin)
      )
    end

    assert_match(/must be published/, error.message)
  end

  test "rejects unpublished ranking consolidation" do
    consolidation = RankingConsolidation.create!(
      assessment_definition: assessment_definitions(:balanced),
      name: "Draft ranking test",
      status: "draft",
      published_at: nil,
      created_by: @admin
    )
    player = player_profiles(:john_player)

    error = assert_raises(PlayerSkillLevelInference::Error) do
      PlayerSkillLevelInference.call(
        player_profile: player,
        source: consolidation,
        current_user: users(:admin)
      )
    end

    assert_match(/must be published/, error.message)
  end

  test "rejects source with no player score" do
    session = assessment_sessions(:published_no_player_score)
    player = player_profiles(:john_player)

    error = assert_raises(PlayerSkillLevelInference::Error) do
      PlayerSkillLevelInference.call(
        player_profile: player,
        source: session,
        current_user: users(:admin)
      )
    end

    assert_match(/is not eligible/, error.message)
end
  end