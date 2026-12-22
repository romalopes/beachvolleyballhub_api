module Api
  module V1
    class LocationsController < ApplicationController
      include Pagination
      include LocationPayloads

      NEARBY_DEFAULT_RADIUS_KM = 25.0
      NEARBY_MAX_RADIUS_KM = 100.0
      NEARBY_DEFAULT_LIMIT = 20
      NEARBY_MAX_LIMIT = 50

      # `nearby` is read-only discovery available to signed-out visitors,
      # mirroring `OrganisationsController#nearby`. Everything else in this
      # controller is authenticated management.
      before_action :require_authentication, except: %i[nearby]
      before_action :set_location, only: %i[show update verify reject archive activate destroy]
      before_action :require_location_oversight!, only: %i[update verify reject archive activate destroy]

      # Public discovery: curated playing locations near a point.
      # Only active, verified locations explicitly flagged is_place_to_play
      # with valid coordinates. Counts are aggregate-only (no private names).
      def nearby
        latitude = params[:latitude]
        longitude = params[:longitude]
        radius_input = params[:radius_km].presence || NEARBY_DEFAULT_RADIUS_KM
        errors = GeoRadius.errors_for(latitude, longitude, radius_input)
        errors << "radius_km must be no greater than #{NEARBY_MAX_RADIUS_KM.to_i}" if
          errors.empty? && Float(radius_input) > NEARBY_MAX_RADIUS_KM

        limit = nearby_limit(errors)
        return render json: { errors: errors }, status: :unprocessable_entity if errors.any?

        latitude, longitude, radius_km = GeoRadius.point(latitude, longitude, radius_input)
        min_latitude, max_latitude, min_longitude, max_longitude =
          GeoRadius.bounding_box(latitude, longitude, radius_km)
        distance_sql = ActiveRecord::Base.sanitize_sql_array(
          [ GeoRadius::HAVERSINE_SQL, latitude, latitude, longitude ]
        )

        locations = Location
                      .selectable
                      .where(is_place_to_play: true)
                      .where.not(latitude: nil, longitude: nil)
                      .where(
                        "locations.latitude BETWEEN ? AND ? AND locations.longitude BETWEEN ? AND ?",
                        min_latitude, max_latitude, min_longitude, max_longitude
                      )
                      .where(
                        GeoRadius::HAVERSINE_DISTANCE_SQL,
                        latitude, latitude, longitude, radius_km
                      )
                      .select("locations.*", "#{distance_sql} AS distance_km")
                      .order(Arel.sql("distance_km ASC"), :id)
                      .limit(limit)

        render json: { locations: locations.map { |location| nearby_location_metadata(location) } }
      end

      def index
        scope = Location.includes(:aliases).ordered
        if ActiveModel::Type::Boolean.new.cast(params[:created_by_me])
          account = Current.user.account
          scope = account ? scope.where(proposed_by_account_id: account.id) : scope.none
        elsif !location_oversight?
          scope = scope.usable_by(Current.user.account)
        end
        scope = scope.search(params[:q]).distinct if params[:q].present?
        scope = scope.where(status: params[:status]) if params[:status].present?
        if params[:verification_status].present?
          scope = scope.where(verification_status: params[:verification_status])
        end
        if params[:is_place_to_play].present?
          scope = scope.where(
            is_place_to_play: ActiveModel::Type::Boolean.new.cast(params[:is_place_to_play]),
          )
        end
        records, meta = paginate(scope)
        rows = records.map { |location| location_summary(location) }
        render json: { data: rows, locations: rows, meta: meta }
      end

      def show
        unless @location.usable_by?(Current.user.account) || location_oversight?
          return render json: { error: "Location not found" }, status: :not_found
        end

        render json: { location: location_detail(@location) }
      end

      def create
        # An optional `organisation_id` inside the location payload links the
        # new venue to an organisation at birth. Only that organisation's
        # officers (or site oversight) may propose on its behalf.
        organisation_id = params[:location]&.[](:organisation_id).presence
        organisation = nil
        if organisation_id
          organisation = Organisation.find_by(id: organisation_id)
          if organisation.nil?
            return render json: { errors: [ "Organisation not found" ] }, status: :not_found
          end
          unless organisation_officer?(organisation)
            return render json: { errors: [ "Only an owner or administrator of the organisation may propose a venue for it" ] },
                           status: :forbidden
          end
        end

        location = Location.new(location_params)
        location.proposed_by_account = Current.user.account
        if Current.user.admin? || Current.user.curator?
          location.verification_status = "verified"
          location.verified_by_account = Current.user.account
          location.verified_at = Time.current
          # Oversight-only: classification captured atomically with verification.
          # Default to false (not a place to play) unless explicitly set to true.
          flag = params[:location]&.[](:is_place_to_play)
          location.is_place_to_play = flag.nil? ? false : truthy_flag?(flag)
        else
          location.verification_status = "proposed"
          # Default to true for proposed locations (user is proposing a place to play)
          location.is_place_to_play = false
        end
        location.status = "active"
        geocoding_fingerprint = prepare_geocoding(location)
        if location.save
          # A proposal made for an organisation joins its venue list at birth,
          # so the organisation's members can see and schedule the venue while
          # it awaits verification.
          link_to_organisation(organisation, location) if organisation
          LocationGeocodingJob.perform_later(location.id, geocoding_fingerprint) if geocoding_fingerprint
          render json: { location: location_detail(location) }, status: :created
        else
          render json: { errors: location.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def update
        @location.assign_attributes(location_params)
        # Oversight-only reclassification: ordinary callers cannot change it.
        if params[:location]&.key?(:is_place_to_play)
          if location_oversight?
            flag, flag_ok = parse_place_to_play_flag(params[:location][:is_place_to_play])
            unless flag_ok
              return render json: { errors: [ "is_place_to_play must be true or false" ] },
                            status: :unprocessable_entity
            end
            @location.is_place_to_play = flag
          end
          # Non-oversight: silently ignore (update action is oversight-gated
          # for verified venues; the propose flow never reaches here).
        end
        geocoding_fingerprint = prepare_geocoding(@location)
        if @location.save
          LocationGeocodingJob.perform_later(@location.id, geocoding_fingerprint) if geocoding_fingerprint
          render json: { location: location_detail(@location) }
        else
          render json: { errors: @location.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def verify
        account = Current.user.account
        unless account
          return render json: { errors: [ "An account is required to verify a location" ] },
                        status: :unprocessable_entity
        end

        flag_input = params[:is_place_to_play].nil? ? params[:location]&.[](:is_place_to_play) : params[:is_place_to_play]
        flag, flag_ok = parse_place_to_play_flag(flag_input)
        unless flag_ok
          return render json: { errors: [ "is_place_to_play must be true or false" ] },
                        status: :unprocessable_entity
        end

        # Verification + classification saved atomically; neither persists alone.
        Location.transaction do
          @location.verify!(account)
          @location.update!(is_place_to_play: flag)
        end
        render json: { location: location_detail(@location) }
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      def reject
        @location.reject!
        render json: { location: location_detail(@location) }
      end

      def archive
        @location.archive!
        render json: { location: location_detail(@location) }
      end

      def activate
        if @location.status == "merged"
          return render json: { errors: [ "Merged locations cannot be activated" ] },
                        status: :unprocessable_entity
        end

        @location.activate!
        render json: { location: location_detail(@location) }
      end

      def destroy
        @location.destroy!
        head :no_content
      end

      private

      def set_location
        scope = Location.includes(:aliases, :courts)
        @location = scope.find_by(slug: params[:id]) || scope.find_by(id: params[:id])
        raise ActiveRecord::RecordNotFound unless @location
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Location not found" }, status: :not_found
      end

      def require_location_oversight!
        return if location_oversight?

        render json: { error: "Only a curator or admin can manage canonical locations" },
               status: :forbidden
      end

      # Whether the caller may propose a venue on the organisation's behalf:
      # site oversight, or an active owner/administrator membership.
      def organisation_officer?(organisation)
        return true if Current.user.admin? || Current.user.curator?

        account = Current.user.account
        account && OrganisationMembership.active.manageable
                                        .for_account(account)
                                        .where(organisation_id: organisation.id)
                                        .exists?
      end

      # The attach rule for *existing* venues still requires a verified record;
      # a proposal born here is attached by the same officer act that created
      # it, so the selectable check is deliberately skipped.
      def link_to_organisation(organisation, location)
        association = organisation.organisation_locations.build(location: location)
        association.save(validate: false)
      end

      def nearby_limit(errors)
        return NEARBY_DEFAULT_LIMIT if params[:limit].blank?

        limit = Integer(params[:limit], 10)
        if limit <= 0
          errors << "limit must be a positive integer"
          return NEARBY_DEFAULT_LIMIT
        end

        [ limit, NEARBY_MAX_LIMIT ].min
      rescue ArgumentError, TypeError
        errors << "limit must be a positive integer"
        NEARBY_DEFAULT_LIMIT
      end

      # Aggregate-only counts: distinct active organisations using this
      # venue as their default, and distinct active independent groups
      # (no organisation, shared visibility only) using it as default.
      # Private groups are never counted (would leak their existence).
      def nearby_location_metadata(location)
        organisations_count = Organisation
                                .where(status: "active", default_location_id: location.id)
                                .distinct
                                .count
        independent_groups_count = Group
                                     .active
                                     .where(visibility: "shared", organisation_id: nil, default_location_id: location.id)
                                     .distinct
                                     .count
        {
          id: location.id,
          name: location.name,
          slug: location.slug,
          location_type: location.location_type,
          formatted_address: location.formatted_address,
          locality: location.locality,
          administrative_area: location.administrative_area,
          country_code: location.country_code,
          country: location.country && {
            code: location.country.code,
            name: location.country.name,
            flag_emoji: location.country.flag_emoji
          },
          latitude: location.latitude,
          longitude: location.longitude,
          distance_km: location.distance_km.to_f.round(1),
          organisations_count: organisations_count,
          independent_groups_count: independent_groups_count
        }
      end

      def truthy_flag?(value)
        ActiveModel::Type::Boolean.new.cast(value)
      end

      # Returns [flag, valid?]. Missing/nil input defaults to false (not a place to play) but is valid. Non-boolean input is invalid.
      def parse_place_to_play_flag(value)
        return [ false, true ] if value.nil?
        return [ true, true ] if value == true || value.to_s == "true" || value.to_s == "1"
        return [ false, true ] if value == false || value.to_s == "false" || value.to_s == "0" || value.to_s == ""

        [ false, false ]
      end

      def location_params
        permitted = params.require(:location).permit(
          :name, :location_type, :formatted_address, :locality, :administrative_area,
          :country_code, :timezone, :latitude, :longitude, :geocoding_status,
          :source, :source_reference, :coordinate_source, :is_place_to_play,
          aliases_attributes: %i[id name source _destroy]
        )
        # The flag is an oversight-only classification; never mass-assign it
        # for ordinary callers (handled explicitly in create/update/verify).
        permitted.delete(:is_place_to_play) unless location_oversight?
        unless location_oversight?
          permitted.delete(:latitude)
          permitted.delete(:longitude)
          permitted.delete(:geocoding_status)
          permitted.delete(:coordinate_source)
          permitted.delete(:source)
          permitted.delete(:source_reference)
        end
        permitted
      end

      def prepare_geocoding(location)
        # User manually set lat/long — try reverse geocoding to fill in the address.
        if location.latitude.present? && location.longitude.present? &&
           (location.will_save_change_to_latitude? || location.will_save_change_to_longitude?)
          if location.coordinate_source != "manual" && Geocoding::Client.configured?
            # Validate coordinate ranges before calling the geocoding API.
            if location.latitude < -90 || location.latitude > 90 ||
               location.longitude < -180 || location.longitude > 180
              location.geocoding_status = "failed"
              return nil
            end

            begin
              result = Geocoding::Client.new.reverse(location.latitude, location.longitude)
            rescue Geocoding::Error => e
              location.geocoding_status = "failed"
              Rails.logger.error("[geocoding] reverse geocode failed for location #{location.id}: #{e.message}")
              return nil
            end

            if result
              location.formatted_address = result.formatted_address || location.formatted_address
              location.locality = result.locality || location.locality
              location.administrative_area = result.administrative_area || location.administrative_area
              location.country_code = result.country_code || location.country_code
              # Also set country_id from the country_code for the new association
              if result.country_code.present?
                country = Country.find_by(code: result.country_code.upcase)
                location.country_id = country.id if country
              end
              location.coordinate_source = result.provider
              location.source_reference = result.provider_reference
              location.geocoding_status = "resolved"
            else
              location.geocoding_status = "failed"
            end
          else
            location.geocoding_status = "manual"
            location.coordinate_source = "manual"
          end
          return nil
        end

        address_changed = location.new_record? || %w[name formatted_address locality administrative_area country_code].any? do |attribute|
          location.will_save_change_to_attribute?(attribute)
        end
        return nil unless address_changed && location.coordinate_source != "manual"

        location.latitude = nil
        location.longitude = nil
        location.coordinate_source = nil
        location.source_reference = nil
        location.geocoding_status = "not_requested"
        return nil unless location.geocodable? && Geocoding::Client.configured?

        location.geocoding_status = "pending"
        location.geocoding_fingerprint
      end
    end
  end
end
