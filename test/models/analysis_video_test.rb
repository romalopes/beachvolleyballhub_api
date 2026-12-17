require "test_helper"

class AnalysisVideoTest < ActiveSupport::TestCase
  setup do
    @analysis = analyses(:coach_led_draft)
  end

  def attach_uploaded_video(analysis_video, byte_size:, content_type: "video/mp4")
    # The bytes are a stub: the limit checks read the blob's byte_size and
    # content_type columns, so those are set explicitly. That makes a 500 MB
    # limit testable at both boundaries without a half-gigabyte fixture.
    analysis_video.file.attach(
      io: StringIO.new("stub video bytes"),
      filename: "clip.mp4",
      content_type: content_type,
      identify: false
    )
    analysis_video.file.blob.update!(byte_size: byte_size)
  end

  test "an uploaded video at exactly the size limit is valid" do
    analysis_video = AnalysisVideo.new(analysis: @analysis, source_type: "upload")
    attach_uploaded_video(analysis_video, byte_size: AnalysisVideo::MAX_UPLOAD_SIZE)

    assert analysis_video.valid?
  end

  test "an uploaded video above the size limit is refused" do
    analysis_video = AnalysisVideo.new(analysis: @analysis, source_type: "upload")
    attach_uploaded_video(analysis_video, byte_size: AnalysisVideo::MAX_UPLOAD_SIZE + 1)

    assert_not analysis_video.valid?
    assert_includes analysis_video.errors[:file], "is too large"
  end

  test "an uploaded file that is not a video is refused" do
    analysis_video = AnalysisVideo.new(analysis: @analysis, source_type: "upload")
    attach_uploaded_video(analysis_video, byte_size: 1.megabyte, content_type: "text/plain")

    assert_not analysis_video.valid?
    assert_includes analysis_video.errors[:file], "must be a video"
  end
end
