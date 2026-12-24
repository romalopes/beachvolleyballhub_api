# Authorization for private one-to-one conversations (IDENTITY-291).
#
# The boundary is server-side: a conversation is readable and writable only by
# its participants, and starting one is an account-level action whose recipient
# rules (block status) are enforced by Conversations::Start. Deny by default,
# per ApplicationPolicy.
class ConversationPolicy < ApplicationPolicy
  def show?    = participant?
  def update?  = participant?
  def mark_read? = participant?
  def send_message? = participant?
  def archive? = participant?

  # Starting a conversation needs an authenticated account with an Account row;
  # whether the *recipient* is reachable (not blocked, exists, not self) is the
  # service's job, because it is a property of the pair rather than the actor.
  def create? = account.present?

  class Scope < ApplicationPolicy::Scope
    def resolve
      account = user&.account
      return scope.none if account.nil?

      scope.joins(:conversation_participants)
           .where(conversation_participants: { account_id: account.id })
    end
  end

  private

  def participant?
    account.present? &&
      record.is_a?(Conversation) &&
      record.conversation_participants.exists?(account_id: account.id)
  end
end
