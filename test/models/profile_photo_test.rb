require "test_helper"

class ProfilePhotoTest < ActiveSupport::TestCase
  setup do
    @account = accounts(:one)
    @account_profile = @account.create_account_profile!(profile_visibility: "public")
  end

  def new_photo
    ProfilePhoto.new(account_profile: @account_profile, visibility: "public", position: 0)
  end

  def attach_photo_image(photo, byte_size:, content_type: "image/png")
    # The bytes are a stub: the limit checks read the blob's byte_size and
    # content_type columns, so those are set explicitly. That makes a 10 MB
    # limit testable at both boundaries without a ten-megabyte fixture.
    photo.image.attach(
      io: StringIO.new("stub image bytes"),
      filename: "photo.png",
      content_type: content_type,
      identify: false
    )
    photo.image.blob.update!(byte_size: byte_size)
  end

  test "an image at exactly the size limit is valid" do
    photo = new_photo
    attach_photo_image(photo, byte_size: ProfilePhoto::MAX_IMAGE_SIZE)

    assert photo.valid?
  end

  test "an image above the size limit is refused" do
    photo = new_photo
    attach_photo_image(photo, byte_size: ProfilePhoto::MAX_IMAGE_SIZE + 1)

    assert_not photo.valid?
    assert_includes photo.errors[:image], "must be smaller than 10 MB"
  end

  test "a file that is not a JPEG, PNG, or WebP image is refused" do
    photo = new_photo
    attach_photo_image(photo, byte_size: 1.megabyte, content_type: "text/plain")

    assert_not photo.valid?
    assert_includes photo.errors[:image], "must be a JPEG, PNG, or WebP image"
  end
end
