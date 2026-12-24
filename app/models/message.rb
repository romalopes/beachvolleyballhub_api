# One text message inside a private Conversation (IDENTITY-291).
#
# Text-only by design: no attachments, no ActiveStorage — the plan forbids media
# in this implementation, so none of the plumbing exists here.
#
# Deletion is a soft delete (`deleted_at`): other participants see a tombstone
# rather than a gap, per the plan's recommended lifecycle rules (§4.5). Editing
# stamps `edited_at`; the edit window is enforced by the policy, not here.
#
# The sender is always the authenticated Account — callers must never accept a
# client-supplied sender id (plan §6.4).
class Message < ApplicationRecord
  belongs_to :conversation
  belongs_to :sender, class_name: "Account", inverse_of: :sent_messages

  BODY_MAX_LENGTH = 4_000

  validates :body, presence: true, length: { maximum: BODY_MAX_LENGTH }

  scope :visible, -> { where(deleted_at: nil) }
  scope :ordered, -> { order(created_at: :asc, id: :asc) }
  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  class << self
    # Total unread messages across every conversation `account` participates in:
    # visible messages from the other side, newer than that conversation's
    # participant row read mark. One query drives the navigation badge; the
    # per-conversation counts on the inbox are computed by the controller.
    def unread_count_for(account)
      joins(conversation: :conversation_participants)
        .visible
        .where(conversation_participants: { account_id: account.id })
        .where.not(sender_id: account.id)
        .where("messages.created_at > COALESCE(conversation_participants.last_read_at, '-infinity')")
        .count
    end
  end

  def edited? = edited_at.present?

  def deleted? = deleted_at.present?

  # Tombstones keep history explicable without disclosing the removed text.
  def as_payload
    {
      id: id,
      conversation_id: conversation_id,
      sender: sender && {
        id: sender.id,
        name: sender.full_name,
        slug: sender.slug
      },
      body: deleted? ? nil : body,
      deleted: deleted?,
      edited: edited?,
      edited_at: edited_at,
      created_at: created_at
    }
  end
end
