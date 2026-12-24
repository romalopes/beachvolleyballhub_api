# Authorization for a single text message (IDENTITY-291).
#
# Reading follows the conversation's participant rule; editing and soft-deleting
# belong to the sender alone. A third account cannot reach another pair's
# message by supplying ids — participant? is checked for every read-shaped
# action, sender? for every write-shaped one.
class MessagePolicy < ApplicationPolicy
  def show?    = participant?
  def update?  = sender?
  def destroy? = sender?

  private

  def participant?
    account.present? &&
      record.is_a?(Message) &&
      record.conversation.conversation_participants.exists?(account_id: account.id)
  end

  def sender?
    account.present? && record.is_a?(Message) && record.sender_id == account.id
  end
end
