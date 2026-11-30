# frozen_string_literal: true

require "test_helper"

class SkillLevelCalculator::SkillLevelFromScoreTest < ActiveSupport::TestCase
  def test_valid_scores_map_to_correct_levels
    # Boundary tests - lower bounds
    assert_equal "B",    SkillLevelCalculator::SkillLevelFromScore.call(0)
    assert_equal "B",    SkillLevelCalculator::SkillLevelFromScore.call(19)

    assert_equal "BB",   SkillLevelCalculator::SkillLevelFromScore.call(20)
    assert_equal "BB",   SkillLevelCalculator::SkillLevelFromScore.call(34)

    assert_equal "BBB",  SkillLevelCalculator::SkillLevelFromScore.call(35)
    assert_equal "BBB",  SkillLevelCalculator::SkillLevelFromScore.call(49)

    assert_equal "A",    SkillLevelCalculator::SkillLevelFromScore.call(50)
    assert_equal "A",    SkillLevelCalculator::SkillLevelFromScore.call(64)

    assert_equal "AA",   SkillLevelCalculator::SkillLevelFromScore.call(65)
    assert_equal "AA",   SkillLevelCalculator::SkillLevelFromScore.call(79)

    assert_equal "AAA",  SkillLevelCalculator::SkillLevelFromScore.call(80)
    assert_equal "AAA",  SkillLevelCalculator::SkillLevelFromScore.call(89)

    assert_equal "AAAA", SkillLevelCalculator::SkillLevelFromScore.call(90)
    assert_equal "AAAA", SkillLevelCalculator::SkillLevelFromScore.call(100)
  end

  def test_invalid_scores_return_nil
    assert_nil SkillLevelCalculator::SkillLevelFromScore.call(nil)
    assert_nil SkillLevelCalculator::SkillLevelFromScore.call("")
    assert_nil SkillLevelCalculator::SkillLevelFromScore.call(" ")
    assert_nil SkillLevelCalculator::SkillLevelFromScore.call("abc")
    assert_nil SkillLevelCalculator::SkillLevelFromScore.call(-1)
    assert_nil SkillLevelCalculator::SkillLevelFromScore.call(101)
    assert_nil SkillLevelCalculator::SkillLevelFromScore.call(1000)
  end

  def test_string_scores_are_parsed
    assert_equal "B",    SkillLevelCalculator::SkillLevelFromScore.call("0")
    assert_equal "BB",   SkillLevelCalculator::SkillLevelFromScore.call("20")
    assert_equal "BBB",  SkillLevelCalculator::SkillLevelFromScore.call("35")
    assert_equal "A",    SkillLevelCalculator::SkillLevelFromScore.call("50")
    assert_equal "AA",   SkillLevelCalculator::SkillLevelFromScore.call("65")
    assert_equal "AAA",  SkillLevelCalculator::SkillLevelFromScore.call("80")
    assert_equal "AAAA", SkillLevelCalculator::SkillLevelFromScore.call("90")
    assert_equal "AAAA", SkillLevelCalculator::SkillLevelFromScore.call("100")
  end

  def test_string_scores_with_whitespace
    assert_equal "B",    SkillLevelCalculator::SkillLevelFromScore.call("  0  ")
    assert_equal "BB",   SkillLevelCalculator::SkillLevelFromScore.call("  20  ")
    assert_equal "AAAA", SkillLevelCalculator::SkillLevelFromScore.call("  100  ")
  end

  def test_decimal_scores_are_truncated
    assert_equal "B",    SkillLevelCalculator::SkillLevelFromScore.call(19.9)
    assert_equal "BB",   SkillLevelCalculator::SkillLevelFromScore.call(20.1)
    assert_equal "BBB",  SkillLevelCalculator::SkillLevelFromScore.call(49.9)
    assert_equal "A",    SkillLevelCalculator::SkillLevelFromScore.call(64.9)
  end

  def test_valid_score_predicate
    assert SkillLevelCalculator::SkillLevelFromScore.valid_score?(0)
    assert SkillLevelCalculator::SkillLevelFromScore.valid_score?(19)
    assert SkillLevelCalculator::SkillLevelFromScore.valid_score?(20)
    assert SkillLevelCalculator::SkillLevelFromScore.valid_score?(100)
    assert_not SkillLevelCalculator::SkillLevelFromScore.valid_score?(nil)
    assert_not SkillLevelCalculator::SkillLevelFromScore.valid_score?("")
    assert_not SkillLevelCalculator::SkillLevelFromScore.valid_score?(" ")
    assert_not SkillLevelCalculator::SkillLevelFromScore.valid_score?("abc")
    assert_not SkillLevelCalculator::SkillLevelFromScore.valid_score?(-1)
    assert_not SkillLevelCalculator::SkillLevelFromScore.valid_score?(101)
  end

  def test_all_levels_returns_all_labels
    levels = SkillLevelCalculator::SkillLevelFromScore.all_levels
    assert_equal ["B", "BB", "BBB", "A", "AA", "AAA", "AAAA"], levels
  end

  def test_range_for_level
    assert_equal 0..19,  SkillLevelCalculator::SkillLevelFromScore.range_for_level("B")
    assert_equal 20..34, SkillLevelCalculator::SkillLevelFromScore.range_for_level("BB")
    assert_equal 35..49, SkillLevelCalculator::SkillLevelFromScore.range_for_level("BBB")
    assert_equal 50..64, SkillLevelCalculator::SkillLevelFromScore.range_for_level("A")
    assert_equal 65..79, SkillLevelCalculator::SkillLevelFromScore.range_for_level("AA")
    assert_equal 80..89, SkillLevelCalculator::SkillLevelFromScore.range_for_level("AAA")
    assert_equal 90..100, SkillLevelCalculator::SkillLevelFromScore.range_for_level("AAAA")
    assert_nil SkillLevelCalculator::SkillLevelFromScore.range_for_level("INVALID")
  end

  def test_all_levels_covered_by_ranges
    SkillLevelCalculator::SkillLevelFromScore.all_levels.each do |level|
      range = SkillLevelCalculator::SkillLevelFromScore.range_for_level(level)
      assert_not_nil range, "Level #{level} should have a range"
      assert SkillLevelCalculator::SkillLevelFromScore.valid_score?(range.min)
      assert SkillLevelCalculator::SkillLevelFromScore.valid_score?(range.max)
      assert_equal level, SkillLevelCalculator::SkillLevelFromScore.call(range.min)
      assert_equal level, SkillLevelCalculator::SkillLevelFromScore.call(range.max)
    end
  end

  def test_no_gaps_in_ranges
    ranges = SkillLevelCalculator::SkillLevelFromScore.all_levels.map do |level|
      SkillLevelCalculator::SkillLevelFromScore.range_for_level(level)
    end

    # Check that ranges are contiguous (no gaps)
    ranges.each_cons(2) do |r1, r2|
      assert_equal r1.max + 1, r2.min, "Ranges should be contiguous"
    end

    # First range should start at 0, last should end at 100
    assert_equal 0, ranges.first.min
    assert_equal 100, ranges.last.max
  end
end