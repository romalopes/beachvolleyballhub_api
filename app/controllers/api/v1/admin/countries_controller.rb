# Admin country management: index/create/update/destroy, backing the
# `/settings/countries` page.
#
# Only administrators can mutate countries. Countries with associated
# organisations or locations cannot be deleted, so the FK stays intact.
module Api
  module V1
    module Admin
      class CountriesController < ApplicationController
        include RequestLogging
        before_action :authorize_admin!

        PER_PAGE = 25

        # GET /api/v1/admin/countries
        #
        # Filters: q (name/code match), is_bvb_country, has_organisations,
        # has_locations. Sort: name/code/continent, order: asc/desc.
        # Paginated with page/per_page.
        def index
          scope = Country.all
          scope = scope.where("name ILIKE :q OR code ILIKE :q", q: "%#{sanitize_like(params[:q])}%") if params[:q].present?
          scope = scope.where(is_bvb_country: true) if truthy?(params[:is_bvb_country])
          scope = scope.where("EXISTS (SELECT 1 FROM organisations o WHERE o.represented_country_id = countries.id)") if truthy?(params[:has_organisations])
          scope = scope.where("EXISTS (SELECT 1 FROM locations l WHERE l.country_id = countries.id)") if truthy?(params[:has_locations])

          sort_column = %w[name code continent].include?(params[:sort]) ? params[:sort] : "name"
          sort_direction = params[:order] == "desc" ? "desc" : "asc"
          scope = scope.order(sort_column => sort_direction)

          total = scope.count
          page = [ params[:page].to_i, 1 ].max
          per_page = params[:per_page].to_i
          per_page = PER_PAGE if per_page <= 0

          countries = scope.offset((page - 1) * per_page).limit(per_page)

          organisation_counts = Organisation.where(represented_country_id: countries.map(&:id))
                                             .group(:represented_country_id).count
          location_counts = Location.where(country_id: countries.map(&:id))
                                     .group(:country_id).count

          render json: {
            countries: countries.map { |c| country_json(c, organisation_counts, location_counts) },
            meta: { page: page, per_page: per_page, total: total, total_pages: (total.to_f / per_page).ceil }
          }
        end

        # POST /api/v1/admin/countries
        def create
          country = Country.new(country_params)
          if country.save
            render json: { country: country_json(country) }, status: :created
          else
            render json: { errors: country.errors.full_messages }, status: :unprocessable_entity
          end
        end

        # PATCH/PUT /api/v1/admin/countries/:id
        def update
          country = Country.find(params[:id])
          if country.update(country_params)
            render json: { country: country_json(country) }
          else
            render json: { errors: country.errors.full_messages }, status: :unprocessable_entity
          end
        rescue ActiveRecord::RecordNotFound
          render json: { error: "Country not found" }, status: :not_found
        end

        # DELETE /api/v1/admin/countries/:id
        def destroy
          country = Country.find(params[:id])
          if Organisation.exists?(represented_country_id: country.id) || Location.exists?(country_id: country.id)
            render json: { error: "Cannot delete country with associated organisations or locations" }, status: :unprocessable_entity
          else
            country.destroy
            head :no_content
          end
        rescue ActiveRecord::RecordNotFound
          render json: { error: "Country not found" }, status: :not_found
        end

        private

        def country_params
          params.require(:country).permit(:name, :code, :continent, :flag_emoji, :is_bvb_country)
        end

        def truthy?(value)
          ActiveModel::Type::Boolean.new.cast(value) == true
        end

        def sanitize_like(value)
          value.to_s.gsub(/[\\%_]/) { |m| "\\#{m}" }
        end

        def country_json(country, organisation_counts = nil, location_counts = nil)
          json = {
            id: country.id,
            code: country.code,
            name: country.name,
            continent: country.continent,
            flag_emoji: country.flag_emoji,
            is_bvb_country: country.is_bvb_country
          }
          if organisation_counts
            json[:organisation_count] = organisation_counts[country.id] || 0
          end
          if location_counts
            json[:location_count] = location_counts[country.id] || 0
          end
          json
        end
      end
    end
  end
end
