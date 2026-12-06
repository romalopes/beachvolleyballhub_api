# Public profile read endpoint - accessible to anonymous visitors when the
# AccountProfile is set to visibility: public.
#
# This controller is separate from the auth-gated /api/v1/accounts/:id endpoint.
class Api::V1::PublicProfilesController < ApplicationController
  # Anonymous access is allowed for the show action
  skip_before_action :require_authentication, raise: false
  before_action :set_account
  before_action :authorize_visibility!

  # GET /api/v1/public_profiles/:slug
  def show
    render json: { profile: @profile.as_public_json(viewer: Current.user) }
  end

  # GET /api/v1/public_profiles/:slug/dashboard
  def dashboard
    # Build a dashboard summary from visible records only
    # Reuses the same visibility logic as the tab endpoints
    render json: { dashboard: @profile.dashboard_summary(Current.user) }
  end

  # GET /api/v1/public_profiles/:slug/player
  def player
    # Return player portfolio entries visible to this viewer
    render json: { player: @profile.player_portfolio(Current.user) }
  end

  # GET /api/v1/public_profiles/:slug/coach
  def coach
    # Return coach portfolio entries visible to this viewer
    render json: { coach: @profile.coach_portfolio(Current.user) }
  end

  # GET /api/v1/public_profiles/:slug/photos
  def photos
    # Return public profile photos only
    render json: { photos: @profile.public_photos }
  end

  # GET /api/v1/public_profiles/:slug/videos
  def videos
    # Return public profile videos only
    render json: { videos: @profile.public_videos }
  end

  # GET /api/v1/public_profiles/:slug/about
  def about
    # Already rendered in show::as_public_json, but kept for explicit routing
    render json: { about: @profile.as_public_json(viewer: Current.user) }
  end

  private

  def set_account
    # Resolve by slug first, then by numeric id (same convention as locations)
    @account = Account.find_by(slug: params[:slug]) ||
               Account.find_by(id: params[:slug]) ||
               render_not_found_response
    return unless @account

    # Load the account profile, build one if none exists
    @profile = @account.account_profile || @account.build_account_profile
    @profile ||= AccountProfile.new(account: @account)
  end

  def authorize_visibility!
    # 404 if the profile is private and the viewer is not the owner
    # This keeps "hidden" profiles indistinguishable from missing ones
    unless @profile.publicly_visible? ||
           (Current.user&.account&.id == @account.id) ||
           Current.user&.admin? ||
           Current.user&.curator?
      render_not_found_response
    end
  end
end