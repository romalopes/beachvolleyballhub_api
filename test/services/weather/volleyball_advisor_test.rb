require "test_helper"

class Weather::VolleyballAdvisorTest < ActiveSupport::TestCase
  def assess(current = {}, rain_chance_percent: nil, weights: nil, conditions: nil,
             wind_direction_preferences: nil, beach_wind_direction_preferences: nil)
    Weather::VolleyballAdvisor.assess(
      current: current,
      rain_chance_percent: rain_chance_percent,
      weights: weights,
      conditions: conditions,
      wind_direction_preferences: wind_direction_preferences,
      beach_wind_direction_preferences: beach_wind_direction_preferences
    )
  end

  test "calm, mild conditions score excellent with no warnings" do
    result = assess(
      {
        wind_kph: 8.0,
        wind_gust_kph: 10.0,
        temperature_c: 24.0,
        feels_like_c: 24.0,
        uv_index: 4.0,
        humidity_percent: 55
      },
      rain_chance_percent: 10
    )

    assert_equal 100, result[:score]
    assert_equal "Excellent", result[:label]
    assert_empty result[:warnings]
    assert_not result[:safety_override]
    assert_includes result[:advice].first, "Calm wind"
  end

  test "strong wind triggers a safety warning and lowers the score" do
    result = assess({ wind_kph: 45.0, wind_gust_kph: 50.0, temperature_c: 24.0 })

    assert result[:score] < 50
    assert_includes result[:warnings], "Dangerous gusts: postpone play and secure equipment."
    assert result[:safety_override]
  end

  test "gustiness adds both advice and a score penalty" do
    calm = assess({ wind_kph: 18.0, temperature_c: 24.0 })
    gusty = assess({ wind_kph: 18.0, wind_gust_kph: 40.0, temperature_c: 24.0 })

    assert gusty[:score] < calm[:score]
    assert_includes gusty[:advice].last, "Gusty conditions"
  end

  test "extreme feels-like heat warns independently of the score" do
    result = assess({ wind_kph: 5.0, temperature_c: 39.0, feels_like_c: 41.0 })

    assert_includes result[:warnings], "Extreme heat: high risk of heat stress; avoid strenuous play."
    assert result[:safety_override]
    assert_includes result[:advice], "Hot conditions: hydrate frequently and take shade breaks."
  end

  test "heavy rain chance warns and drags the score down" do
    result = assess({ wind_kph: 10.0, temperature_c: 22.0 }, rain_chance_percent: 85)

    assert_equal 74, result[:score] # 25% rain weight drops a perfect day to "Good" band
    assert_equal "Challenging", result[:label] # rain is outside the comfort range
    assert result[:outside_comfort_range]
    assert_equal 1, result[:comfort_range_violations].size
    violation = result[:comfort_range_violations].first
    assert_equal "rain", violation[:factor]
    assert_equal 85, violation[:value]
    assert_equal "%", violation[:unit]
    assert_equal "maximum", violation[:limit_type]
    assert_equal 40, violation[:limit]
    assert_equal "rain_chance", violation[:measurement]
    assert_includes result[:warnings], "Heavy rain expected: sand and surrounding surfaces may be unsafe."
    assert result[:safety_override]
  end

  test "extreme UV warns without a high wind or rain penalty" do
    result = assess({ wind_kph: 5.0, temperature_c: 22.0, uv_index: 11.0 })

    assert_includes result[:warnings], "Extreme UV: limit time in direct sun."
    assert result[:safety_override]
  end

  test "missing data renormalises weights instead of failing" do
    result = assess({ wind_kph: 12.0 })

    assert_equal 85, result[:score] # wind 85 with its full 40% weight
    assert_equal "Excellent", result[:label]
    assert_empty result[:warnings]
  end

  test "no data at all scores unknown with no safety claims" do
    result = assess({})

    assert_nil result[:score]
    assert_equal "Unknown", result[:label]
    assert_empty result[:advice]
    assert_empty result[:warnings]
    assert_not result[:safety_override]
  end

  test "numeric strings are accepted and malformed values are ignored" do
    result = assess(
      {
        wind_kph: "12.5",
        temperature_c: "not-a-number",
        humidity_percent: Float::INFINITY
      },
      rain_chance_percent: "20"
    )

    assert_equal 91, result[:score]
    assert_equal "Excellent", result[:label]
    assert_empty result[:warnings]
  end

  test "labels follow the plan bands" do
    {
      90 => "Excellent", 75 => "Good", 55 => "Fair", 35 => "Poor", 10 => "Unsuitable"
    }.each do |band_score, expected_label|
      assert_equal expected_label, Weather::VolleyballAdvisor.new(current: {}).send(:label_for, band_score)
    end
  end

  test "custom weights change the score without changing warnings" do
    current = { wind_kph: 45.0, temperature_c: 24.0, uv_index: 2.0, humidity_percent: 50 }
    defaults = assess(current, rain_chance_percent: 10)
    custom = assess(
      current,
      rain_chance_percent: 10,
      weights: { wind: 0, temperature: 25, rain: 25, uv: 25, humidity: 25 }
    )

    assert_operator custom[:score], :>, defaults[:score]
    assert_equal defaults[:warnings], custom[:warnings]
    assert custom[:safety_override]
  end

  test "missing and zero-weight measurements are excluded" do
    result = assess(
      { wind_kph: 45.0, temperature_c: 24.0 },
      weights: { wind: 0, temperature: 100, rain: 0, uv: 0, humidity: 0 }
    )

    assert_equal 100, result[:score]
    assert_includes result[:warnings], "Dangerous gusts: postpone play and secure equipment."
  end

  test "returns unknown when no positive-weight measurement is available" do
    result = assess(
      { wind_kph: 10.0 },
      weights: { wind: 0, temperature: 100, rain: 0, uv: 0, humidity: 0 }
    )

    assert_nil result[:score]
    assert_equal "Unknown", result[:label]
  end

  test "rejects malformed custom weights" do
    assert_raises(ArgumentError) do
      assess({ wind_kph: 10.0 }, weights: { wind: 100 })
    end
    assert_raises(ArgumentError) do
      assess(
        { wind_kph: 10.0 },
        weights: { wind: 20, temperature: 20, rain: 20, uv: 20, humidity: 10 }
      )
    end
  end

  test "excellent conditions with no violations stay excellent" do
    result = assess(
      { wind_kph: 8.0, temperature_c: 24.0, feels_like_c: 24.0, uv_index: 4.0, humidity_percent: 55 },
      rain_chance_percent: 10
    )

    assert_equal 100, result[:score]
    assert_equal "Excellent", result[:label]
    assert_not result[:outside_comfort_range]
    assert_empty result[:comfort_range_violations]
  end

  test "temperature above maximum becomes challenging with a maximum violation" do
    result = assess(
      { wind_kph: 8.0, temperature_c: 41.0, uv_index: 4.0, humidity_percent: 55 },
      rain_chance_percent: 10
    )

    assert_equal "Challenging", result[:label]
    assert result[:outside_comfort_range]
    assert_equal 1, result[:comfort_range_violations].size
    violation = result[:comfort_range_violations].first
    assert_equal "temperature", violation[:factor]
    assert_equal 41.0, violation[:value]
    assert_equal "\u00B0C", violation[:unit]
    assert_equal "maximum", violation[:limit_type]
    assert_equal 40.0, violation[:limit]
    assert_equal "air_temperature", violation[:measurement]
  end

  test "temperature below minimum becomes challenging with a minimum violation" do
    result = assess(
      { wind_kph: 8.0, temperature_c: 3.0, uv_index: 4.0, humidity_percent: 55 },
      rain_chance_percent: 10
    )

    assert_equal "Challenging", result[:label]
    assert result[:outside_comfort_range]
    violation = result[:comfort_range_violations].first
    assert_equal "temperature", violation[:factor]
    assert_equal 3.0, violation[:value]
    assert_equal "minimum", violation[:limit_type]
    assert_equal 5.0, violation[:limit]
  end

  test "feels_like is preferred over air temperature for violations" do
    result = assess(
      { wind_kph: 8.0, temperature_c: 30.0, feels_like_c: 42.0, uv_index: 4.0, humidity_percent: 55 },
      rain_chance_percent: 10
    )

    assert_equal "Challenging", result[:label]
    violation = result[:comfort_range_violations].first
    assert_equal 42.0, violation[:value]
    assert_equal "feels_like", violation[:measurement]
  end

  test "temperature exactly at a boundary is inside the comfort range" do
    result = assess(
      { wind_kph: 8.0, temperature_c: 40.0, uv_index: 4.0, humidity_percent: 55 },
      rain_chance_percent: 10
    )

    # 40 °C is the configured maximum, so it is inside the comfort range:
    # no violation is reported. The label still comes from the score.
    assert_equal "Good", result[:label]
    assert_not result[:outside_comfort_range]
    assert_empty result[:comfort_range_violations]
  end

  test "wind above comfortable maximum produces a wind violation" do
    result = assess(
      { wind_kph: 25.0, temperature_c: 24.0, uv_index: 4.0, humidity_percent: 55 },
      rain_chance_percent: 10
    )

    assert_equal "Challenging", result[:label]
    violation = result[:comfort_range_violations].first
    assert_equal "wind", violation[:factor]
    assert_equal 25.0, violation[:value]
    assert_equal "km/h", violation[:unit]
    assert_equal "maximum", violation[:limit_type]
    assert_equal 20.0, violation[:limit]
    assert_nil violation[:measurement]
  end

  test "rain above comfortable maximum produces a rain chance violation" do
    result = assess({ wind_kph: 10.0, temperature_c: 22.0 }, rain_chance_percent: 50)

    assert_equal "Challenging", result[:label]
    violation = result[:comfort_range_violations].first
    assert_equal "rain", violation[:factor]
    assert_equal 50, violation[:value]
    assert_equal "%", violation[:unit]
    assert_equal "maximum", violation[:limit_type]
    assert_equal 40.0, violation[:limit]
    assert_equal "rain_chance", violation[:measurement]
  end

  test "rain derived from precipitation uses a precipitation estimate measurement" do
    result = assess({ wind_kph: 10.0, temperature_c: 22.0, precipitation_mm: 5.0 })

    assert_equal "Challenging", result[:label]
    violation = result[:comfort_range_violations].first
    assert_equal "rain", violation[:factor]
    assert_equal 65, violation[:value]
    assert_equal "precipitation_estimate", violation[:measurement]
  end

  test "uv above comfortable maximum produces a uv violation" do
    result = assess(
      { wind_kph: 8.0, temperature_c: 24.0, uv_index: 8.0, humidity_percent: 55 },
      rain_chance_percent: 10
    )

    assert_equal "Challenging", result[:label]
    violation = result[:comfort_range_violations].first
    assert_equal "uv", violation[:factor]
    assert_equal 8.0, violation[:value]
    assert_equal "index", violation[:unit]
    assert_equal "maximum", violation[:limit_type]
    assert_equal 6.0, violation[:limit]
  end

  test "humidity above comfortable maximum produces a humidity violation" do
    result = assess(
      { wind_kph: 8.0, temperature_c: 24.0, uv_index: 4.0, humidity_percent: 85.0 },
      rain_chance_percent: 10
    )

    assert_equal "Challenging", result[:label]
    violation = result[:comfort_range_violations].first
    assert_equal "humidity", violation[:factor]
    assert_equal 85.0, violation[:value]
    assert_equal "%", violation[:unit]
    assert_equal "maximum", violation[:limit_type]
    assert_equal 70.0, violation[:limit]
  end

  test "multiple violations are returned in factor order" do
    result = assess(
      { wind_kph: 25.0, temperature_c: 42.0, uv_index: 9.0, humidity_percent: 85.0 },
      rain_chance_percent: 50
    )

    assert_equal "Challenging", result[:label]
    factors = result[:comfort_range_violations].map { |v| v[:factor] }
    assert_equal %w[temperature wind rain uv humidity], factors
  end

  test "poor label keeps poor even when outside the comfort range" do
    result = assess(
      { wind_kph: 45.0, temperature_c: 42.0, uv_index: 9.0, humidity_percent: 85.0 },
      rain_chance_percent: 50
    )

    assert_equal "Poor", result[:label]
    assert result[:outside_comfort_range]
    assert result[:comfort_range_violations].any?
  end

  test "unsuitable label keeps unsuitable even when outside the comfort range" do
    result = assess(
      { wind_kph: 50.0, temperature_c: 45.0, uv_index: 12.0, humidity_percent: 95.0 },
      rain_chance_percent: 95
    )

    assert_equal "Unsuitable", result[:label]
    assert result[:outside_comfort_range]
  end

  test "unknown with no data has no comfort range violations" do
    result = assess({})

    assert_nil result[:score]
    assert_equal "Unknown", result[:label]
    assert_not result[:outside_comfort_range]
    assert_empty result[:comfort_range_violations]
  end

  test "missing measurements are ignored without violations" do
    result = assess({ wind_kph: 10.0 })

    assert_equal "Excellent", result[:label]
    assert_not result[:outside_comfort_range]
    assert_empty result[:comfort_range_violations]
  end

  test "numeric strings and malformed values do not break violation detection" do
    result = assess(
      { wind_kph: "50", temperature_c: "hot", uv_index: "nine", humidity_percent: Float::INFINITY },
      rain_chance_percent: "95"
    )

    assert_equal "Unsuitable", result[:label]
    factors = result[:comfort_range_violations].map { |v| v[:factor] }
    assert_includes factors, "wind"
    assert_includes factors, "rain"
    refute_includes factors, "temperature"
    refute_includes factors, "uv"
    refute_includes factors, "humidity"
  end

  test "zero weight factors are still evaluated for comfort range violations" do
    result = assess(
      { wind_kph: 50.0, temperature_c: 24.0 },
      rain_chance_percent: 10,
      weights: { wind: 0, temperature: 100, rain: 0, uv: 0, humidity: 0 }
    )

    assert_equal "Challenging", result[:label]
    assert result[:outside_comfort_range]
    assert_equal %w[wind], result[:comfort_range_violations].map { |v| v[:factor] }
  end

  test "comfort range violations layer Challenging on top of the normal score" do
    result = assess(
      { wind_kph: 8.0, temperature_c: 42.0, uv_index: 4.0, humidity_percent: 55 },
      rain_chance_percent: 10
    )

    # 83.5 from normal factor scoring; no extra penalty is added for the violation.
    assert_equal 84, result[:score]
    assert_equal "Challenging", result[:label]
    assert result[:outside_comfort_range]
  end

  test "safety warnings remain independent of comfort range violations" do
    result = assess(
      { wind_kph: 45.0, temperature_c: 42.0 },
      rain_chance_percent: 10
    )

    assert result[:safety_override]
    assert_includes result[:warnings], "Dangerous gusts: postpone play and secure equipment."
    assert_includes result[:warnings], "Extreme heat: high risk of heat stress; avoid strenuous play."
    assert result[:outside_comfort_range]
  end

  test "custom comfort range limits are honored" do
    custom = {
      temperature: { min_c: 15.0, ideal_min_c: 17.0, ideal_max_c: 28.0, max_c: 30.0 },
      wind: { ideal_max_kph: 10.0, comfortable_max_kph: 20.0, high_kph: 40.0 },
      rain: { preferred_max_percent: 20.0, comfortable_max_percent: 40.0, high_percent: 80.0 },
      uv: { preferred_max: 3.0, comfortable_max: 6.0, high: 10.0 },
      humidity: { preferred_max_percent: 60.0, comfortable_max_percent: 70.0, high_percent: 90.0 }
    }

    result = assess(
      { wind_kph: 8.0, temperature_c: 32.0, uv_index: 4.0, humidity_percent: 55 },
      rain_chance_percent: 10,
      conditions: custom
    )

    assert_equal "Challenging", result[:label]
    violation = result[:comfort_range_violations].first
    assert_equal "temperature", violation[:factor]
    assert_equal 32.0, violation[:value]
    assert_equal 30.0, violation[:limit]
  end

  test "unknown remains unknown even when a measured condition is outside the comfort range" do
    result = assess(
      { wind_kph: 50.0 },
      weights: { wind: 0, temperature: 100, rain: 0, uv: 0, humidity: 0 }
    )

    assert_nil result[:score]
    assert_equal "Unknown", result[:label]
    assert result[:outside_comfort_range]
    assert_equal %w[wind], result[:comfort_range_violations].map { |v| v[:factor] }
  end

  test "wind direction preferences do not create comfort range violations" do
    result = assess(
      { wind_kph: 12.0, temperature_c: 24.0, wind_direction: "NE" },
      rain_chance_percent: 10,
      wind_direction_preferences: { "NE" => "bad" }
    )

    assert_not result[:outside_comfort_range]
    assert_empty result[:comfort_range_violations]
  end

  test "gustiness alone does not create a comfort range violation" do
    result = assess(
      { wind_kph: 12.0, wind_gust_kph: 45.0, temperature_c: 24.0 },
      rain_chance_percent: 10
    )

    assert_not result[:outside_comfort_range]
    assert_empty result[:comfort_range_violations]
    assert_includes result[:warnings], "Dangerous gusts: postpone play and secure equipment."
  end

  test "a challenging result without safety warnings does not set safety_override" do
    result = assess(
      { wind_kph: 25.0, temperature_c: 24.0, uv_index: 4.0, humidity_percent: 55 },
      rain_chance_percent: 10
    )

    assert_equal "Challenging", result[:label]
    assert_empty result[:warnings]
    assert_not result[:safety_override]
  end

end
