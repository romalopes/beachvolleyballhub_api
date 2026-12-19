# Public read-only country list, used to populate country selects across the
# SPA (location form, profile nationality, organisation represented country).
# Admin CRUD lives in Api::V1::Admin::CountriesController.
class Api::V1::CountriesController < Api::V1::ApplicationController
  def index
    countries = Country.ordered.map do |c|
      { id: c.id, code: c.code, name: c.name, continent: c.continent, flag_emoji: c.flag_emoji, is_bvb_country: c.is_bvb_country }
    end
    render json: { countries: countries }
  end
end
