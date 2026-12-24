# One Account's participation in a Conversation (IDENTITY-291).
#
# Carries the per-participant lifecycle state a shared conversation row cannot
# hold: where this participant has read up to (`last_read_at`), and whether they
# archived or muted the conversation *for themselves* (`archived_at`,
# `muted_at`). Archiving never destroys the conversation — the other
# participant keeps it (plan §4.5: no ambiguous global delete).
class ConversationParticipant < ApplicationRecord
  belongs_to :conversation
  belongs_to :account

  # Mirrored by the (conversation_id, account_id) unique index.
  validates :account_id, uniqueness: { scope: :conversation_id }

  scope :for_account, ->(account) {
    where(account_id: account.is_a?(Account) ? account.id : account)
  }

  def mark_read!(at: Time.current)
    update!(last_read_at: at) if last_read_at.nil? || last_read_at < at
  end

  def archive!
    update!(archived_at: Time.current)
  end

  def unarchive!
    update!(archived_at: nil)
  end

  def archived?
    archived_at.present?
  end
end
