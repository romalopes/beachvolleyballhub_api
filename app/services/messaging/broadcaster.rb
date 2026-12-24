# Pushes live updates to Action Cable subscribers (IDENTITY-291 Phase 5).
#
# Delivery is deliberately best-effort: the persisted API is the source of
# truth and the SPA refetches when a socket is unavailable (plan §6.5). Every
# broadcast is therefore wrapped — a socket failure must never fail a send or
# publish whose rows already committed. Payloads reuse the same shapes the
# JSON API returns, and no message or announcement body is ever logged.
module Messaging
  module Broadcaster
    module_function

    def message_created(message)
      broadcast("conversation:#{message.conversation_id}",
                event: "message.created", message: message.as_payload)
    end

    def message_updated(message)
      broadcast("conversation:#{message.conversation_id}",
                event: "message.updated", message: message.as_payload)
    end

    def announcement_published(announcement)
      broadcast(announcement_stream(announcement),
                event: "announcement.created", announcement: announcement.as_payload)
    end

    def announcement_updated(announcement)
      broadcast(announcement_stream(announcement),
                event: "announcement.updated", announcement: announcement.as_payload)
    end

    def announcement_removed(announcement)
      broadcast(announcement_stream(announcement),
                event: "announcement.removed", announcement: announcement.as_payload)
    end

    def broadcast(stream, payload)
      ActionCable.server.broadcast(stream, payload)
    rescue StandardError => e
      Rails.logger.error("[messaging] broadcast failed for stream=#{stream}: #{e.class}: #{e.message}")
    end

    def announcement_stream(announcement)
      "group:#{announcement.group_id}:announcements"
    end
  end
end
