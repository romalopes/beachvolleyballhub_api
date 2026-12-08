# Owner-managed VideoReference rows for an AccountProfile. The underlying Video
# catalogue/storage model is reused; removing a gallery item never deletes a
# video that may also be referenced by a drill, skill, or training session.
class Api::V1::Me::ProfileVideosController < Api::V1::Me::PublicProfilesController
  before_action :authorize_gallery!
  before_action :set_reference, only: %i[update destroy]

  def index
    render json: { videos: @profile.public_videos(Current.user).map { |reference| profile_video_payload(reference) } }
  end

  def create
    @profile.save! if @profile.new_record?
    source_url = video_params[:source_url].to_s.strip
    return render json: { errors: [ "A video URL is required" ] }, status: :unprocessable_entity if source_url.blank?

    video = Video.find_or_create_from_url!(source_url, video_attributes)
    return render json: { errors: [ "The URL is not a supported video" ] }, status: :unprocessable_entity unless video
    if video.created_by_id == Current.user.id
      video.update!(video_attributes.except(:created_by))
    elsif video_params[:visibility] == "private" || !video.published_and_shared?
      return render json: { errors: [ "You cannot change visibility on another owner's video" ] }, status: :forbidden
    end
    if @profile.video_references.exists?(video_id: video.id)
      return render json: { errors: [ "This video is already in the gallery" ] }, status: :conflict
    end

    @reference = @profile.video_references.build(reference_params.merge(video: video))
    if @reference.save
      render json: { video: profile_video_payload(@reference) }, status: :created
    else
      render json: { errors: @reference.errors.full_messages }, status: :unprocessable_entity
    end
  rescue ActiveRecord::RecordInvalid => error
    render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
  end

  def update
    if video_params[:visibility].present?
      unless @reference.video.created_by_id == Current.user.id
        return render json: { errors: [ "Only the video owner can change its visibility" ] }, status: :forbidden
      end
      @reference.video.visibility = video_params[:visibility] == "public" ? "shared" : "private"
      @reference.video.status = "published"
      @reference.video.published_at ||= Time.current
    end

    ActiveRecord::Base.transaction do
      @reference.video.save! if @reference.video.changed?
      @reference.update!(reference_params)
    end
    render json: { video: profile_video_payload(@reference) }
  rescue ActiveRecord::RecordInvalid => error
    render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
  end

  def destroy
    @reference.destroy
    head :no_content
  end

  private

  def authorize_gallery!
    authorize @profile, :update?
  end

  def set_reference
    @reference = @profile.video_references.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render_not_found_response
  end

  def video_params
    params.fetch(:video, ActionController::Parameters.new).permit(
      :source_url, :title, :description, :visibility
    )
  end

  def video_attributes
    {
      created_by: Current.user,
      title: video_params[:title],
      description: video_params[:description],
      status: "published",
      published_at: Time.current,
      visibility: video_params[:visibility] == "private" ? "private" : "shared"
    }
  end

  def reference_params
    params.fetch(:reference, ActionController::Parameters.new).permit(
      :title, :description, :position, :start_seconds, :end_seconds
    )
  end
end
