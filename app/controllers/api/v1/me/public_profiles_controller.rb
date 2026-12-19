# Owner-only public profile management.
class Api::V1::Me::PublicProfilesController < Api::V1::PublicProfilesController
  skip_before_action :ensure_public_profiles_enabled!
  before_action :require_authentication
  before_action :authorize_profile_management!, only: %i[update avatar destroy_avatar cover_image destroy_cover_image]

  # GET /api/v1/me/public_profile
  def show
    render json: {
      profile: @profile.as_public_json(viewer: Current.user),
      tabs: @profile.tab_metadata(viewer: Current.user),
      viewer: { is_owner: true, can_edit: true }
    }
  end

  # PATCH /api/v1/me/public_profile
  def update
    if @profile.update(profile_params)
      render json: {
        profile: @profile.as_public_json(viewer: Current.user),
        tabs: @profile.tab_metadata(viewer: Current.user)
      }
    else
      render json: { errors: @profile.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # GET /api/v1/me/public_profile/preview
  def preview
    render json: {
      profile: @profile.as_public_json(viewer: nil),
      tabs: @profile.tab_metadata(viewer: nil),
      preview: true
    }
  end

  # POST avatar
  def avatar
    return render json: { errors: [ "No avatar file provided" ] }, status: :unprocessable_entity unless params[:avatar]
    @profile.avatar = params[:avatar]
    if @profile.save
      render json: { profile: @profile.as_public_json(viewer: Current.user) }
    else
      render json: { errors: @profile.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # DELETE avatar
  def destroy_avatar
    @profile.avatar.purge if @profile.avatar.attached?
    head :no_content
  end

  # POST cover_image
  def cover_image
    return render json: { errors: [ "No cover image file provided" ] }, status: :unprocessable_entity unless params[:cover_image]
    @profile.cover_image = params[:cover_image]
    if @profile.save
      render json: { profile: @profile.as_public_json(viewer: Current.user) }
    else
      render json: { errors: @profile.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # DELETE cover_image
  def destroy_cover_image
    @profile.cover_image.purge if @profile.cover_image.attached?
    head :no_content
  end

  private

  def set_account
    @account = Current.user.account || render_not_found_response
    return unless @account
    @profile = @account.account_profile || @account.build_account_profile
  end

  def authorize_visibility!
    authorize @profile, :show?
  end

  def authorize_profile_management!
    authorize @profile, :update?
  end

  def profile_params
    source = params[:account_profile].presence || params[:profile].presence
    return ActionController::Parameters.new if source.blank?

    permitted = source.permit(
      :display_name, :bio, :nationality, :nationality_id, :languages, :years_experience,
      :website, :profile_visibility, section_visibility: {}, social_links: {}
    )
    if permitted[:section_visibility].is_a?(ActionController::Parameters)
      permitted[:section_visibility] = permitted[:section_visibility].to_unsafe_h
    end

    # If nationality (country code) is provided, look up the Country and set nationality_id
    if permitted[:nationality].present? && permitted[:nationality_id].blank?
      country = Country.find_by(code: permitted[:nationality].upcase)
      permitted[:nationality_id] = country.id if country
    end

    permitted
  end
end
