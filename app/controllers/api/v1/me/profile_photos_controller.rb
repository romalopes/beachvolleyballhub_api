# Owner CRUD for the public-profile photo gallery. Public reads and image bytes
# remain in Api::V1::PublicProfilesController so anonymous and owner responses
# share the same payload and authorization rules.
class Api::V1::Me::ProfilePhotosController < Api::V1::Me::PublicProfilesController
  MAX_PHOTOS = 30

  before_action :authorize_gallery!
  before_action :set_photo, only: %i[update destroy]

  def index
    render json: { photos: @profile.public_photos(Current.user).map { |photo| profile_photo_payload(photo) } }
  end

  def create
    ensure_profile_persisted!
    if @profile.profile_photos.count >= MAX_PHOTOS
      return render json: { errors: [ "A gallery can contain at most #{MAX_PHOTOS} photos" ] }, status: :unprocessable_entity
    end

    @photo = @profile.profile_photos.build(photo_params)
    @photo.image = uploaded_image
    if @photo.save
      render json: { photo: profile_photo_payload(@photo) }, status: :created
    else
      render json: { errors: @photo.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def update
    @photo.image = uploaded_image if uploaded_image.present?
    if @photo.update(photo_params)
      render json: { photo: profile_photo_payload(@photo) }
    else
      render json: { errors: @photo.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def destroy
    @photo.destroy
    head :no_content
  end

  def reorder
    ids = Array(params[:ids]).map { |id| Integer(id, exception: false) }.compact
    photos = @profile.profile_photos.where(id: ids)
    return render_not_found_response unless photos.count == ids.uniq.size && ids.uniq.size == ids.size

    ProfilePhoto.transaction do
      ids.each_with_index { |id, index| photos.where(id: id).update_all(position: index, updated_at: Time.current) }
    end
    render json: { photos: @profile.public_photos(Current.user).map { |photo| profile_photo_payload(photo) } }
  end

  private

  def authorize_gallery!
    authorize @profile, :update?
  end

  def ensure_profile_persisted!
    @profile.save! if @profile.new_record?
  end

  def set_photo
    @photo = @profile.profile_photos.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render_not_found_response
  end

  def uploaded_image
    params[:image] || params.dig(:profile_photo, :image)
  end

  def photo_params
    params.fetch(:profile_photo, ActionController::Parameters.new).permit(
      :caption, :taken_on, :visibility, :position, :featured
    )
  end
end
