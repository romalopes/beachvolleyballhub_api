module Api
  module V1
    class WeatherSharesController < ApplicationController
      before_action :require_authentication, only: [:create]
      before_action :set_snapshot, only: [:destroy, :metadata]

      # POST /api/v1/weather_shares
      def create
        latitude = parse_coordinate(:lat, -90..90)
        return if performed?

        longitude = parse_coordinate(:lon, -180..180)
        return if performed?

        location_name = params[:location_name].to_s.strip
        if location_name.blank?
          render json: { error: "location_name is required" }, status: :unprocessable_entity
          return
        end

        forecast_target_time = parse_forecast_target_time
        return if performed? && forecast_target_time.nil?

        # Fetch weather data for the snapshot
        forecast = WeatherApi.fetch_forecast(latitude, longitude).deep_dup

        # Use the forecast target time if provided, otherwise use current.
        # Hourly entries carry the same measurements as `current`, so the
        # selected time becomes the snapshot's current conditions.
        selected_hour = nil
        if forecast_target_time
          selected_hour = find_forecast_hour(forecast, forecast_target_time)
          forecast[:current] = selected_hour if selected_hour
        end

        # Calculate volleyball assessment, preferring the selected hour's own
        # rain chance over the first day's when a time was chosen.
        volleyball = personalized_assessment(
          forecast,
          rain_chance_percent: selected_hour&.then { |hour| hour[:rain_chance_percent] || hour["rain_chance_percent"] }
        )

        # Build the snapshot
        snapshot = Current.user.account.weather_share_snapshots.build(
          latitude: latitude,
          longitude: longitude,
          location_name: location_name,
          forecast_target_time: forecast_target_time,
          timezone: forecast[:location]&.dig(:timezone),
          weather_data: forecast,
          volleyball_score: volleyball[:score],
          volleyball_label: volleyball[:label],
          volleyball_warnings: volleyball[:warnings],
          volleyball_advice: volleyball[:advice],
          volleyball_safety_override: volleyball[:safety_override],
          volleyball_outside_comfort_range: volleyball[:outside_comfort_range],
          volleyball_comfort_range_violations: volleyball[:comfort_range_violations]
        )

        if snapshot.save
          WeatherShareImageGeneratorJob.perform_later(snapshot)

          render json: {
            public_token: snapshot.public_token,
            public_url: snapshot.public_url,
            image_url: snapshot.image_url,
            expires_at: snapshot.expires_at&.iso8601,
            created_at: snapshot.created_at.iso8601
          }, status: :created
        else
          render json: { errors: snapshot.errors.full_messages }, status: :unprocessable_entity
        end
      rescue WeatherApi::ConfigurationError => error
        render json: { error: error.message }, status: :service_unavailable
      rescue WeatherApi::ProviderError => error
        Rails.logger.warn("WeatherAPI request failed: #{error.message}")
        render json: { error: "Weather forecast is temporarily unavailable" }, status: :bad_gateway
      rescue StandardError => error
        Rails.logger.error("Weather share forecast failed: #{error.class}: #{error.message}")
        render json: { error: "Weather forecast is temporarily unavailable" }, status: :bad_gateway
      end

      # DELETE /api/v1/weather_shares/:public_token
      def destroy
        authorize_snapshot_owner!
        return if performed?

        @snapshot.revoke!
        head :no_content
      end

      # GET /api/v1/weather_shares/:public_token/metadata (public)
      def metadata
        unless @snapshot&.active?
          render json: { error: "Share not found or has expired" }, status: :not_found
          return
        end

        weather_data = @snapshot.weather_data || {}

        render json: {
          public_token: @snapshot.public_token,
          location_name: @snapshot.location_name,
          latitude: @snapshot.latitude,
          longitude: @snapshot.longitude,
          forecast_target_time: @snapshot.forecast_target_time&.iso8601,
          timezone: @snapshot.timezone,
          current: weather_data["current"] || weather_data[:current] || {},
          forecast: weather_data["forecast"] || weather_data[:forecast] || [],
          volleyball: @snapshot.volleyball_assessment,
          image_url: @snapshot.image_url,
          canonical_url: @snapshot.public_url,
          expires_at: @snapshot.expires_at&.iso8601,
          created_at: @snapshot.created_at.iso8601
        }
      end

      private

      def set_snapshot
        @snapshot = WeatherShareSnapshot.find_by(public_token: params[:public_token])
        render json: { error: "Share not found" }, status: :not_found unless @snapshot
      end

      def authorize_snapshot_owner!
        return if @snapshot&.account_id == Current.user&.account&.id

        render json: { error: "Not authorized" }, status: :forbidden
      end

      def parse_coordinate(name, range)
        value = Float(params[name], exception: false)
        return value if value&.finite? && range.cover?(value)

        render json: { error: "#{name} must be a number between #{range.begin} and #{range.end}" },
               status: :unprocessable_entity
        nil
      end

      def parse_forecast_target_time
        return nil unless params[:forecast_target_time].present?

        parsed = Time.zone.parse(params[:forecast_target_time])
        return parsed if parsed

        render json: { error: "forecast_target_time must be a valid ISO8601 timestamp" },
               status: :unprocessable_entity
        nil
      end

      # The timestamps the UI sends come from `WeatherForecastHour#time_epoch`,
      # so match on that epoch exactly instead of comparing formatted strings.
      def find_forecast_hour(forecast, target_time)
        hourly = forecast[:hourly] || forecast["hourly"]
        return nil unless hourly.is_a?(Array)

        hourly.find do |hour|
          (hour[:time_epoch] || hour["time_epoch"]).to_i == target_time.to_i
        end
      end

      def personalized_assessment(forecast, rain_chance_percent: nil)
        pref = Current.user&.account&.weather_advisor_preference
        daily_rain_chance = Array(forecast[:forecast] || forecast["forecast"]).first&.then do |day|
          day[:rain_chance_percent] || day["rain_chance_percent"]
        end

        Weather::VolleyballAdvisor.assess(
          current: forecast[:current] || forecast["current"],
          rain_chance_percent: rain_chance_percent || daily_rain_chance,
          weights: pref&.weights,
          conditions: pref&.effective_conditions,
          wind_direction_preferences: pref&.effective_wind_direction_preferences
        )
      end
    end
  end
end