# Owner-only public profile management.
class Api::V1::Me::PublicProfilesController < Api::V1::PublicProfilesController
  before_action :require_authentication

  # GET /api/v1/me/public_profile
  def show
    render json: { profile: @profile.as_public_json(viewer: Current.user) }
  end

  # PATCH /api/v1/me/public_profile
  def update
    if @profile.update(profile_params)
      render json: { profile: @profile.as_public_json(viewer: Current.user) }
    else
      render json: { errors: @profile.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # GET /api/v1/me/public_profile/preview
  def preview
    render json: { profile: @profile.as_public_json(viewer: nil) }
  end

  # POST avatar
  def avatar
    return render json: { errors: ["No avatar file provided"] }, status: :unprocessable_entity unless params[:avatar]
    @profile.avatar.attach(params[:avatar])
    if @profile.avatar.attached?
      render json: { avatar_url: rails_blob_url(@profile.avatar) }
    else
      render json: { errors: ["Failed to upload avatar"] }, status: :unprocessable_entity
    end
  end

  # DELETE avatar
  def destroy_avatar
    @profile.avatar.purge if @profile.avatar.attached?
    head :no_content
  end

  # POST cover_image
  def cover_image
    return render json: { errors: ["No cover image file provided"] }, status: :unprocessable_entity unless params[:cover_image]
    @profile.cover_image.attach(params[:cover_image])
    if @profile.cover_image.attached?
      render json: { cover_image_url: rails_blob_url(@profile.cover_image) }
    else
      render json: { errors: ["Failed to upload cover image"] }, status: :unprocessable_entity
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
    # no-op: owner always has access to their own profile
  end

  def profile_params
    source = params[:account_profile].presence || params[:profile].presence
    return ActionController::Parameters.new if source.blank?

    permitted = source.permit(
      :display_name, :bio, :nationality, :languages, :years_experience,
      :website, :profile_visibility, section_visibility: {}
    )
    if permitted[:section_visibility].is_a?(ActionController::Parameters)
      permitted[:section_visibility] = permitted[:section_visibility]
                                        .transform_values { |v| v == "public" ? "public" : "private" }
    end
    permitted
  end
end
