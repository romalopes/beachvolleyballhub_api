# An owner-managed photo in an AccountProfile gallery. Visibility is a real
# column (never attachment metadata), so database queries and API responses use
# the same privacy rule. Image bytes are served by an authorized controller.
class ProfilePhoto < ApplicationRecord
  MAX_IMAGE_SIZE = 10.megabytes
  CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  VISIBILITIES = %w[public private].freeze

  belongs_to :account_profile
  has_one_attached :image

  validates :caption, length: { maximum: 500 }, allow_blank: true
  validates :visibility, inclusion: { in: VISIBILITIES }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :image_is_valid

  scope :ordered, -> { order(:position, :id) }
  scope :visible_public, -> { where(visibility: "public") }

  after_save :ensure_single_featured, if: -> { featured? && saved_change_to_featured? }

  def publicly_visible?
    visibility == "public" && account_profile.publicly_visible? &&
      account_profile.section_public?(:photos)
  end

  private

  def image_is_valid
    return errors.add(:image, "must be attached") unless image.attached?

    unless CONTENT_TYPES.include?(image.blob.content_type)
      errors.add(:image, "must be a JPEG, PNG, or WebP image")
    end
    if image.blob.byte_size > MAX_IMAGE_SIZE
      errors.add(:image, "must be smaller than 10 MB")
    end
  end

  def ensure_single_featured
    self.class.where(account_profile_id: account_profile_id)
        .where.not(id: id).where(featured: true).update_all(featured: false)
  end
end
