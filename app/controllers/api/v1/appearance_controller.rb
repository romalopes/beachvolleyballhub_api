# Public read of the appearance preferences users are allowed to select.
#
# The admin curates the allowed subset on the Configuration page (persisted in
# app_settings["allowed_appearances"]). Every client — including logged-out
# visitors — needs to know the allowed set so the appearance control and theme
# resolver can honour the restriction.
class Api::V1::AppearanceController < Api::V1::ApplicationController
  def show
    render json: { allowed: AppSetting.allowed_appearances }
  end
end
