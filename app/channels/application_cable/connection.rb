module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      set_current_user || reject_unauthorized_connection
    end

    private
      # Cookie sessions authenticate the server-rendered UI. The React SPA,
      # served from another origin, instead passes its API bearer token as a
      # `token` query param when opening the socket — the same Session row the
      # JSON API resolves (Authentication#find_session_by_bearer_token),
      # including the expiry check. The token is never logged.
      def set_current_user
        if session = find_cookie_session
          self.current_user = session.user
        elsif session = find_token_session
          self.current_user = session.user
        end
      end

      def find_cookie_session
        Session.find_by(id: cookies.signed[:session_id])
      end

      def find_token_session
        token = request.params[:token].to_s.strip
        return if token.blank?

        session = Session.find_by(api_token: token)
        return if session.nil?
        return if session.api_token_expires_at && session.api_token_expires_at < Time.current

        session
      end
  end
end
