# A text announcement an owner publishes to a Group (IDENTITY-291).
#
# Deliberately NOT a Conversation: an announcement is written once by the
# current group owner, is visible to the group's members, and cannot be replied
# to — different permissions, visibility, and reply behaviour from a private
# conversation (plan §6.1). It is stored once against the Group; recipients are
# derived from *current* membership at publish time for notification fan-out and
# from the same membership rules for read access, never snapshotted as the sole
# authorization source (plan §4.4).
#
# Removal is a soft delete: notification history stays explicable, and the row
# remains auditable (plan §4.5).
class GroupAnnouncement < ApplicationRecord
  belongs_to :group
  belongs_to :author, class_name: "Account", inverse_of: :authored_group_announcements

  BODY_MAX_LENGTH = 4_000

  validates :body, presence: true, length: { maximum: BODY_MAX_LENGTH }

  scope :visible, -> { where(deleted_at: nil) }
  scope :ordered, -> { order(created_at: :desc, id: :desc) }

  def edited? = edited_at.present?

  def deleted? = deleted_at.present?

  def as_payload
    {
      id: id,
      group_id: group_id,
      author: author && {
        id: author.id,
        name: author.full_name,
        slug: author.slug
      },
      body: deleted? ? nil : body,
      deleted: deleted?,
      edited: edited?,
      edited_at: edited_at,
      created_at: created_at
    }
  end
end
