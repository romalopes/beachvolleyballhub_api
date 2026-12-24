# A private one-to-one text conversation between two Accounts (IDENTITY-291).
#
# The canonical unordered participant pair (account_a_id < account_b_id) is
# stored here, mirroring `Friendship`, so a duplicate one-to-one conversation is
# a database unique-index violation rather than an application race
# (index_conversations_on_canonical_participant_pair). Per-participant state —
# read marks, archive, mute — lives on ConversationParticipant, never here, so
# hiding a conversation stays a per-user decision.
#
# `last_message_at` drives inbox ordering and is stamped by Messages::Create.
#
# Out of scope for this implementation: media attachments and member-to-member
# group chat (plan Phase 7). The nullable pair columns leave room for a future
# group conversation without blocking this release.
class Conversation < ApplicationRecord
  has_many :conversation_participants, dependent: :destroy, inverse_of: :conversation
  has_many :messages, dependent: :destroy

  # Inbox order: most recent activity first, id as the deterministic tiebreak.
  scope :ordered_for_inbox, -> { order(last_message_at: :desc, id: :desc) }

  validates :account_a_id, :account_b_id, presence: true
  validate :accounts_must_differ

  class << self
    # Finds the existing one-to-one conversation between two accounts, or
    # creates it. Concurrent callers race on the canonical-pair unique index;
    # the loser rescues the violation and re-reads the winner's row, so exactly
    # one conversation exists either way.
    def find_or_create_between!(one, other)
      a_id, b_id = [ one.id, other.id ].minmax
      where(account_a_id: a_id, account_b_id: b_id).first_or_create!
    rescue ActiveRecord::RecordNotUnique
      # Another request created the same pair between our SELECT and INSERT.
      find_by!(account_a_id: a_id, account_b_id: b_id)
    end
  end

  # The participant row for the given Account (or id), or nil when the account
  # is not part of this conversation.
  def participant_for(account)
    conversation_participants.find_by(account_id: participant_id(account))
  end

  def includes_participant?(account)
    participant_for(account).present?
  end

  # The other side of this one-to-one conversation.
  def other_participant_for(account)
    mine = participant_id(account)
    other_id = mine == account_a_id ? account_b_id : account_a_id
    Account.find_by(id: other_id)
  end

  # Marks the participant's read position. Writing through the participant row
  # keeps unread arithmetic on `messages.created_at > last_read_at` honest.
  def mark_read_for!(account)
    participant = participant_for(account)
    return if participant.nil?

    participant.mark_read!
  end

  private

  def participant_id(account)
    account.is_a?(Account) ? account.id : account.to_i
  end

  def accounts_must_differ
    return if account_a_id.blank? || account_b_id.blank?
    return unless account_a_id == account_b_id

    errors.add(:account_b_id, "cannot be the same as account_a_id")
  end
end
