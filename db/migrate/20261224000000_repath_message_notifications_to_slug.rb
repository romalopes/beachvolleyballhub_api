# Repaths existing "New message" notification deep-links from the numeric
# conversation id to the sender's slug (IDENTITY-291).
#
# The messaging URLs identify a conversation by the OTHER participant's slug —
# the same slug /profiles/{slug} resolves — so `/messages/{slug}` is the only
# shape the SPA's `/messages/:slug` route understands. Rows written before this
# change carry `/messages/{conversation_id}`, which the slug route cannot
# resolve (a bell tap answered 404 "Account not found").
#
# Up:   `/messages/{conversation_id}` → `/messages/{sender_slug}`
# Down: recomputes `/messages/{conversation_id}` from the notifiable message,
#       so the migration is fully reversible.
class RepathMessageNotificationsToSlug < ActiveRecord::Migration[8.1]
  MESSAGE_NOTIFICATIONS = <<~SQL.squish
    notifications.event_type = 'message.received'
    AND notifications.notifiable_type = 'Message'
    AND notifications.target_path LIKE '/messages/%'
  SQL

  def up
    execute <<~SQL.squish
      UPDATE notifications
      SET target_path = '/messages/' || senders.slug,
          updated_at = NOW()
      FROM messages
      INNER JOIN conversations ON conversations.id = messages.conversation_id
      INNER JOIN accounts AS senders ON senders.id = messages.sender_id
      WHERE notifications.notifiable_id = messages.id
        AND #{MESSAGE_NOTIFICATIONS}
    SQL
  end

  def down
    execute <<~SQL.squish
      UPDATE notifications
      SET target_path = '/messages/' || messages.conversation_id::text,
          updated_at = NOW()
      FROM messages
      WHERE notifications.notifiable_id = messages.id
        AND #{MESSAGE_NOTIFICATIONS}
    SQL
  end
end
