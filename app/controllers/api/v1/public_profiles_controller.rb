# Public profile read endpoint - accessible to anonymous visitors when the
# AccountProfile is set to visibility: public.
#
# This controller is separate from the auth-gated /api/v1/accounts/:id endpoint.
class Api::V1::PublicProfilesController < Api::V1::ApplicationController
  # Public profile reads. Owner/admin management lives in Me:: controllers.
  skip_before_action :require_authentication, raise: false
  before_action :ensure_public_profiles_enabled!
  before_action :set_account
  before_action :authorize_visibility!
  before_action :authorize_section!, only: %i[dashboard player coach photos videos about]
  after_action :set_cache_headers

  # GET /api/v1/public_profiles/:slug
  def show
    render json: {
      profile: @profile.as_public_json(viewer: Current.user),
      tabs: @profile.tab_metadata(viewer: Current.user),
      viewer: { is_owner: @profile.owner?(Current.user), can_edit: @profile.manager?(Current.user) }
    }
  end

  # GET /api/v1/public_profiles/:slug/dashboard
  def dashboard
    render json: { dashboard: PublicProfileDashboard.new(profile: @profile, viewer: Current.user).call }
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
    render json: { photos: @profile.public_photos(Current.user).map { |photo| profile_photo_payload(photo) } }
  end

  # GET /api/v1/public_profiles/:slug/videos
  def videos
    render json: { videos: @profile.public_videos(Current.user).map { |reference| profile_video_payload(reference) } }
  end

  # GET /api/v1/public_profiles/:slug/about
  def about
    # Already rendered in show::as_public_json, but kept for explicit routing
    render json: { about: @profile.as_public_json(viewer: Current.user) }
  end

  # Images are authorized before bytes are streamed. Signed blob URLs are not
  # exposed as bearer credentials and private images cannot be hotlinked.
  def avatar_image
    send_profile_attachment(@profile.avatar)
  end

  def cover_image_file
    send_profile_attachment(@profile.cover_image)
  end

  def photo_image
    photo = @profile.profile_photos.find(params[:photo_id])
    unless @profile.manager?(Current.user) || photo.publicly_visible?
      return render_not_found_response
    end
    send_profile_attachment(photo.image)
  rescue ActiveRecord::RecordNotFound
    render_not_found_response
  end

  private

  def ensure_public_profiles_enabled!
    render_not_found_response unless AppSetting.public_profiles_enabled?
  end

  def set_account
    @account = Account.find_by(slug: params[:slug])
    @account ||= Account.find_by(id: params[:slug]) if params[:slug].to_s.match?(/\A\d+\z/)
    return render_not_found_response unless @account
    @profile = @account.account_profile || @account.build_account_profile
  end

  def authorize_visibility!
    authorize @profile, :show?
  end

  def authorize_section!
    key = action_name.to_s
    return if @profile.tab_metadata(viewer: Current.user).any? { |tab| tab[:key] == key }
    render_not_found_response
  end

  def profile_photo_payload(photo)
    identifier = @account.slug.presence || @account.id
    {
      id: photo.id,
      caption: photo.caption,
      taken_on: photo.taken_on,
      visibility: photo.visibility,
      position: photo.position,
      featured: photo.featured,
      image_path: "/profiles/#{identifier}/photos/#{photo.id}/image"
    }
  end

  def profile_video_payload(reference)
    video = reference.video
    {
      id: reference.id,
      title: reference.title,
      description: reference.description,
      position: reference.position,
      start_seconds: reference.start_seconds,
      end_seconds: reference.end_seconds,
      can_embed: reference.can_embed?,
      embed_url: reference.embed_url,
      external_url: reference.external_url,
      video: {
        id: video.id,
        title: video.title,
        description: video.description,
        provider: video.provider,
        provider_label: video.provider_label,
        source_url: video.source_url,
        thumbnail_url: video.thumbnail_url,
        visibility: video.visibility,
        status: video.status
      }
    }
  end

  def send_profile_attachment(attachment)
    return render_not_found_response unless attachment.attached?

    response.headers["X-Content-Type-Options"] = "nosniff"
    send_data attachment.download,
      type: attachment.blob.content_type,
      filename: attachment.filename.to_s,
      disposition: "inline"
  end

  def set_cache_headers
    return unless response.successful?
    if Current.user.nil? && @profile.publicly_visible?
      response.headers["Cache-Control"] = "public, max-age=60, stale-while-revalidate=30"
      response.headers["Vary"] = "Accept"
    else
      response.headers["Cache-Control"] = "private, no-store"
    end
  end
end
