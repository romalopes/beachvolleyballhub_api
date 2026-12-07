# Public profile read endpoint - accessible to anonymous visitors when the
# AccountProfile is set to visibility: public.
#
# This controller is separate from the auth-gated /api/v1/accounts/:id endpoint.
class Api::V1::PublicProfilesController < ApplicationController
  # Anonymous access is allowed for the public show action
  skip_before_action :require_authentication, raise: false
  before_action :set_account
  before_action :authorize_visibility!

  # GET /api/v1/public_profiles/:slug
  def show
    render json: { profile: @profile.as_public_json(viewer: Current.user), tabs: @profile.tab_metadata(viewer: Current.user) }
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

  # Owner endpoints (under /me/public_profile)

  # GET /api/v1/me/public_profile
  def me_show
    # Owner can always see their own profile, even if private
    render json: { profile: @profile.as_public_json(viewer: Current.user), tabs: @profile.tab_metadata(viewer: Current.user) }
  end

  # PATCH /api/v1/me/public_profile
  def me_update
    if @profile.update(profile_params)
      render json: { profile: @profile.as_public_json(viewer: Current.user) }
    else
      render json: { errors: @profile.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # GET /api/v1/me/public_profile/preview
  def preview
    # Owner can preview their profile as others would see it
    render json: { profile: @profile.as_public_json(viewer: nil) }
  end

  # POST /api/v1/me/public_profile/avatar
  def avatar
    unless params[:avatar]
      return render json: { errors: ["No avatar file provided"] }, status: :unprocessable_entity
    end

    @profile.avatar.attach(params[:avatar])
    if @profile.avatar.attached?
      render json: { avatar_url: @profile.avatar.variant(:thumb).processed.service_url }
    else
      render json: { errors: ["Failed to upload avatar"] }, status: :unprocessable_entity
    end
  end

  # DELETE /api/v1/me/public_profile/avatar
  def destroy_avatar
    @profile.avatar.purge if @profile.avatar.attached?
    head :no_content
  end

  # POST /api/v1/me/public_profile/cover_image
  def cover_image
    unless params[:cover_image]
      return render json: { errors: ["No cover image file provided"] }, status: :unprocessable_entity
    end

    @profile.cover_image.attach(params[:cover_image])
    if @profile.cover_image.attached?
      render json: { cover_image_url: @profile.cover_image.variant(:large).processed.service_url }
    else
      render json: { errors: ["Failed to upload cover image"] }, status: :unprocessable_entity
    end
  end

  # DELETE /api/v1/me/public_profile/cover_image
  def destroy_cover_image
    @profile.cover_image.purge if @profile.cover_image.attached?
    head :no_content
  end

  private

  def set_account
    # For owner endpoints (under /me), resolve by current user's account
    # For public endpoints (under /profiles/:slug), resolve by slug
    if params[:slug].present?
      # Public endpoint: resolve by slug or numeric id
      @account = Account.find_by(slug: params[:slug]) ||
                 Account.find_by(id: params[:slug]) ||
                 render_not_found_response
    else
      # Owner endpoint (/me/...): use current user's account
      @account = Current.user&.account || render_not_found_response
    end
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

  def profile_params
    source = params[:account_profile].presence || params[:profile].presence
    return ActionController::Parameters.new if source.blank?

    permitted = source.permit(
      :display_name, :bio, :nationality, :languages, :years_experience,
      :website, :profile_visibility, section_visibility: {}
    )
    permitted[:section_visibility] = permitted[:section_visibility]&.transform_values { |v| v == "public" ? "public" : "private" }
    permitted
  end
end