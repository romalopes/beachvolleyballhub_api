# Minimal crawler HTML with Open Graph metadata. The interactive profile remains
# the React page at /profiles/:slug; this endpoint gives social crawlers a
# server-rendered alternative without exposing private profile data.
class Public::ProfilesController < ApplicationController
  skip_before_action :require_authentication, raise: false
  skip_before_action :resume_session, raise: false

  def show
    account = Account.find_by(slug: params[:slug])
    account ||= Account.find_by(id: params[:slug]) if params[:slug].to_s.match?(/\A\d+\z/)
    @profile = account&.account_profile
    return head :not_found unless AppSetting.public_profiles_enabled? && @profile&.publicly_visible?

    @account = account
    frontend = ENV["FRONTEND_URL"].presence || ENV["APP_FRONTEND_URL"].presence || request.base_url
    @canonical_url = "#{frontend.chomp("/")}/profiles/#{@account.slug}"
    @description = @profile.bio.to_s.truncate(200).presence || "#{@profile.as_public_json[:display_name]}'s beach volleyball profile"
    @image_url = @profile.avatar.attached? ? "#{request.base_url}/api/v1/profiles/#{@account.slug}/avatar" : nil
    response.headers["Cache-Control"] = "public, max-age=300, stale-while-revalidate=60"
    response.headers["Vary"] = "Accept"
    render :show, layout: false
  end
end
