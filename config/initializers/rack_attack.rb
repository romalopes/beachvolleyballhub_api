# Rack::Attack - Rate limiting configuration (Rack::Attack 6.x API)
#
# Limits raised (see FIXES_APPLIED.md / PHASE summaries) to reduce false
# positives on normal user activity while still protecting against abuse.
# localhost is safelisted so development is never rate-limited.

# Throttle by IP address (new 6.x API: options hash as 2nd arg)
Rack::Attack.throttle('ip throttle', limit: 300, period: 1.minute) do |req|
  req.ip
end

# Throttle by authenticated user (if available)
Rack::Attack.throttle('user throttle', limit: 300, period: 1.minute) do |req|
  if req.env['warden'] && req.env['warden'].user
    req.env['warden'].user.id
  else
    req.ip
  end
end

# Public profile reads are anonymous and name-derived, so they receive a
# separate enumeration/abuse budget. Owner writes use the bearer token when
# available and never depend on cookies for the throttle key.
Rack::Attack.throttle('public profile reads', limit: 120, period: 1.minute) do |req|
  req.ip if req.get? && req.path.start_with?('/api/v1/profiles/')
end

Rack::Attack.throttle('public profile owner writes', limit: 60, period: 1.minute) do |req|
  next unless req.path.start_with?('/api/v1/me/public_profile') && !req.get?
  req.env['HTTP_AUTHORIZATION'].presence || req.ip
end

Rack::Attack.throttle('public profile media uploads', limit: 20, period: 1.minute) do |req|
  next unless req.post? && req.path.match?(%r{\A/api/v1/me/public_profile/(avatar|cover_image|photos)\z})
  req.env['HTTP_AUTHORIZATION'].presence || req.ip
end

# Custom throttled responder (Rack::Attack 6.x: throttled_responder instead of throttled_response)
# The lambda receives a Rack::Attack::Request object, not the raw Rack env.
# Match data is stored in request.env['rack.attack.match_data']
Rack::Attack.throttled_responder = lambda do |request|
  match_data = request.env.fetch('rack.attack.match_data', {})
  now = match_data[:epoch_time] || Time.now.to_i
  retry_after = (match_data[:period] - (now % match_data[:period])).to_s
  [
    429,
    {
      'Retry-After' => retry_after,
      'Content-Type' => 'application/json',
      'X-RateLimit-Limit' => '100',
      'X-RateLimit-Remaining' => '0',
      'X-RateLimit-Reset' => retry_after
    },
    [{ error: 'Rate limit exceeded. Please try again later.' }.to_json]
  ]
end

# Safelist specific paths (e.g., health checks)
Rack::Attack.safelist('health check') do |req|
  req.path == '/health' || req.path == '/health/detailed'
end

# Stripe webhooks are server-to-server and signed. They must never be throttled
# or challenged: a rate-limited webhook means a payment that never activates.
# Signature verification, not rate limiting, is the protection here
# (IDENTITY-116, Phase 10).
Rack::Attack.safelist('stripe webhook') do |req|
  req.path == '/api/v1/webhooks/stripe'
end

# Safelist localhost so development is never rate-limited.
Rack::Attack.safelist('localhost') do |req|
  req.ip == '127.0.0.1' || req.ip == '::1' || req.ip == 'localhost'
end

# Billing session creation is expensive (Stripe API call) and user-initiated, so
# it gets a tighter limit than the general request throttle. Checkout, Portal and
# plan changes are the endpoints a script could hammer to create sessions.
BILLING_THROTTLED_PATHS = %w[
  /api/v1/billing/checkout
  /api/v1/billing/portal
  /api/v1/billing/change_subscription
].freeze

Rack::Attack.throttle('billing session creation', limit: 30, period: 1.minute) do |req|
  next unless req.post? && BILLING_THROTTLED_PATHS.include?(req.path)

  req.env['HTTP_AUTHORIZATION'].presence || req.ip
end

# Public contact form (IDENTITY-259).
#
# A layered defence, not a single gate: Rack::Attack bounds the volume, Cloudflare
# Turnstile proves the client is human, and the honeypot catches naive bots.
#
# Limits are deliberately low because the endpoint is anonymous, and configurable
# because a shared club/venue NAT is a legitimate client. `req.ip` is only the
# forwarded address when the trusted-proxy configuration resolves it — see
# config/environments/production.rb.
CONTACT_FORM_PATH = '/api/v1/contact_messages'

CONTACT_BURST_LIMIT = Integer(ENV.fetch('CONTACT_RATE_LIMIT_PER_10_MINUTES', '15'))
CONTACT_DAILY_LIMIT = Integer(ENV.fetch('CONTACT_RATE_LIMIT_PER_DAY', '50'))

Rack::Attack.throttle('contact form per 10 minutes', limit: CONTACT_BURST_LIMIT, period: 10.minutes) do |req|
  next unless req.post? && req.path == CONTACT_FORM_PATH

  req.ip
end

Rack::Attack.throttle('contact form per day', limit: CONTACT_DAILY_LIMIT, period: 1.day) do |req|
  next unless req.post? && req.path == CONTACT_FORM_PATH

  req.ip
end

# Guest conversation replies (IDENTITY-265).
#
# The endpoint is anonymous (the token is the credential) and every accepted
# message sends one email to the crew, so a script with a leaked/guessed link
# must not be able to turn it into a mail cannon. Ten per hour is generous for a
# real conversation and cheap to enforce.
GUEST_ANALYSIS_MESSAGE_PATH = %r{\A/api/v1/analysis_requests/guest_access/[^/]+/messages\z}

Rack::Attack.throttle('guest analysis message', limit: 30, period: 1.hour) do |req|
  next unless req.post? && req.path.match?(GUEST_ANALYSIS_MESSAGE_PATH)

  req.ip
end

# Private messaging (IDENTITY-291).
#
# Message bodies are user content, so the throttle keys on the bearer token
# (or IP when absent), never on anything in the body. The limits are generous
# for a real conversation — a chatty user sends a few messages a minute — but
# cheap enough to stop a script from turning sends or conversation starts into
# a notification cannon.
MESSAGING_SEND_PATH = %r{\A/api/v1/conversations/\d+/messages\z}
MESSAGING_START_PATH = '/api/v1/conversations'
ANNOUNCEMENT_PUBLISH_PATH = %r{\A/api/v1/groups/[^/]+/announcements\z}

Rack::Attack.throttle('messaging send', limit: 60, period: 1.minute) do |req|
  next unless req.post? && req.path.match?(MESSAGING_SEND_PATH)

  req.env['HTTP_AUTHORIZATION'].presence || req.ip
end

Rack::Attack.throttle('messaging conversation start', limit: 20, period: 1.minute) do |req|
  next unless req.post? && req.path == MESSAGING_START_PATH

  req.env['HTTP_AUTHORIZATION'].presence || req.ip
end

Rack::Attack.throttle('announcement publish', limit: 10, period: 1.minute) do |req|
  next unless req.post? && req.path.match?(ANNOUNCEMENT_PUBLISH_PATH)

  req.env['HTTP_AUTHORIZATION'].presence || req.ip
end

# Whitelist specific IPs (e.g., internal services, CI/CD)
# Note: 'whitelist' is deprecated in Rack::Attack 6.x; using conditional skip instead
# or see https://github.com/rack/rack-attack/blob/master/lib/rack/attack/utils.rb
# Rack::Attack.throttle skip for localhost IPs within the throttle block

# Blocklist specific paths or patterns (optional)
# Rack::Attack.blocklist('block suspicious paths') do |req|
#   req.path.include?('/admin') && req.ip == 'known.bad.ip'
# end