# frozen_string_literal: true

# Orchestrates inferring a player's official skill level from a published
# assessment source (AssessmentSession or RankingConsolidation).
#
# The service:
# 1. Validates the source is published/eligible
# 2. Extracts the player's score from the source
# 2. Resolves the score to a skill level via SkillLevelFromScore
# 3. Persists the result on the canonical PlayerProfile atomically
#
# On failure: returns a structured failure with error details.
# On success: returns the updated PlayerProfile with the inferred level.
class PlayerSkillLevelInference
  class Error < StandardError
    attr_reader :errors

    def initialize(errors)
      @errors = Array(errors)
      super(@errors.join(", "))
    end
  end

  # @param player_profile [PlayerProfile] the canonical player profile
  # @param source [AssessmentSession, RankingConsolidation] the source to infer from
  # @param current_user [User] the user initiating the calculation
  # @return [PlayerProfile] the updated player profile with inferred level
  def self.call(player_profile:, source:, current_user:)
    new(player_profile:, source:, current_user:).call
  end

  def initialize(player_profile:, source:, current_user:)
    @player_profile = player_profile
    @source = source
    @current_user = current_user
  end

  def call
    resolve_canonical_profile!
    validate_source!
    extract_score!
    resolve_level!
    persist_result!
    @player_profile
  end

  private

  attr_reader :player_profile, :source, :current_user

  def validate_source!
    unless source.is_a?(AssessmentSession) || source.is_a?(RankingConsolidation)
      raise Error, ["Unsupported source type. Must be AssessmentSession or RankingConsolidation."]
    end

    unless source.published?
      raise Error, ["Source must be published. Current status: #{source.status}."]
    end

    unless source.eligible_for_skill_level_calculation
      raise Error, ["Source is not eligible for skill-level calculation."]
    end

    authorize_access!
  end

  def authorize_access!
    user = @current_user
    return if user&.admin? || user&.curator?

    # For assessment sessions: must be a participant or creator
    if source.is_a?(AssessmentSession)
      can_access = source.participants.exists?(player_profile_id: @canonical_profile.id) ||
                   source.coach_profile&.account_id == user&.account&.id ||
                   source.created_by_id == user&.id

      unless can_access
        raise Error, ["You are not authorized to access this assessment session."]
      end
    end

    # For ranking consolidations: must be the creator
    if source.is_a?(RankingConsolidation)
      can_access = source.created_by_id == user&.id

      unless can_access
        raise Error, ["You are not authorized to access this ranking consolidation."]
      end
    end
  end

  def resolve_canonical_profile!
    @canonical_profile = player_profile.canonical_profile
  end

  def extract_score!
    @score = if @source.is_a?(AssessmentSession)
               extract_assessment_session_score
             else
               extract_consolidation_score
             end

    unless SkillLevelCalculator::SkillLevelFromScore.valid_score?(@score)
      raise Error, ["Player has no valid score in the selected source."]
    end
  end

  def extract_assessment_session_score
    ranking = AssessmentSessionRanking.new(@source).call
    entry = ranking[:ranking].find { |r| r[:player_profile_id] == @canonical_profile.id }

    unless entry && entry[:overall_score].present?
      raise Error, ["Player has no valid score in this assessment session."]
    end

    entry[:overall_score]
  end

  def extract_consolidation_score
    row = @source.rows.find_by(player_profile: @canonical_profile)

    unless row&.average_score.present?
      raise Error, ["Player has no score in this ranking consolidation."]
    end

    row.average_score
  end

  def resolve_level!
    @level = SkillLevelCalculator::SkillLevelFromScore.call(@score)
    @level
  end

  def persist_result!
    ActiveRecord::Base.transaction do
      @canonical_profile.update!(
        official_skill_level: @level,
        official_skill_level_score: @score,
        official_skill_level_source_type: @source.class.name,
        official_skill_level_source_id: @source.id,
        official_skill_level_calculated_at: Time.current
      )
    end
  end
end