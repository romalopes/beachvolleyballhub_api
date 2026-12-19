class Api::V1::CountriesController < Api::V1::ApplicationController
  def index
    countries = Country.ordered.map do |c|
      { id: c.id, code: c.code, name: c.name, flag_emoji: c.flag_emoji }
    end
    render json: { countries: countries }
  end
end
