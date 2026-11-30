# frozen_string_literal: true

# Converts a numeric score (0-100) to a BeachVolleyballHub skill level label.
#
# Score bands (inclusive):
#   0-19   -> B
#   20-34  -> BB
#   35-49  -> BBB
#   50-64  -> A
#   65-79  -> AA
#   80-89  -> AAA
#   90-100 -> AAAA
#
# This mapping matches the existing level labels used in TournamentDivision.
#
# Returns nil for invalid inputs (nil, non-numeric, <0, >100).
module SkillLevelCalculator
  class SkillLevelFromScore
    # Score band boundaries (inclusive lower, inclusive upper)
    BANDS = [
      { min: 0,   max: 19,  level: "B"    },
      { min: 20,  max: 34,  level: "BB"   },
      { min: 35,  max: 49,  level: "BBB"  },
      { min: 50,  max: 64,  level: "A"    },
      { min: 65,  max: 79,  level: "AA"   },
      { min: 80,  max: 89,  level: "AAA"  },
      { min: 90,  max: 100, level: "AAAA" }
    ].freeze

    # Valid score range
    MIN_SCORE = 0
    MAX_SCORE = 100

    # @param score [Numeric, String, nil] the score to convert
    # @return [String, nil] the skill level label, or nil if invalid
    def self.call(score)
      return nil if score.nil?

      # Convert string numbers to numeric
      score = score.is_a?(String) ? score.strip : score
      return nil if score.is_a?(String) && score.empty?

      # Convert to integer (truncating decimals) - but first check if it's a valid number
      return nil unless valid_numeric?(score)

      numeric_score = score.to_i
      return nil unless numeric_score.between?(MIN_SCORE, MAX_SCORE)

      BANDS.find { |band| numeric_score.between?(band[:min], band[:max]) }&.fetch(:level)
    end

    # Validates that a score is within the acceptable range
    # @return [Boolean]
    def self.valid_score?(score)
      return false if score.nil?
      score = score.is_a?(String) ? score.strip : score
      return false if score.is_a?(String) && score.empty?
      return false unless valid_numeric?(score)

      numeric_score = score.to_i
      numeric_score.between?(MIN_SCORE, MAX_SCORE)
    end

    # Returns all valid level labels
    # @return [Array<String>]
    def self.all_levels
      BANDS.map { |b| b[:level] }
    end

    # Returns the score range for a given level
    # @param level [String]
    # @return [Range, nil]
    def self.range_for_level(level)
      band = BANDS.find { |b| b[:level] == level }
      band ? (band[:min]..band[:max]) : nil
    end

    private

    # Check if the value is a valid numeric type that can be converted to integer
    # @return [Boolean]
    def self.valid_numeric?(value)
      case value
      when Integer, Float
        true
      when String
        # String must be a valid integer representation (no decimals, no non-numeric chars)
        value.strip =~ /\A[+-]?\d+\z/
      else
        false
      end
    end
  end
end