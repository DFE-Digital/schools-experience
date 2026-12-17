module Rack
  class Attack
    FAIL2BAN_LIST = %w[
      /etc/passwd
      wp-admin
      wp-login
      wp-includes
      .php
    ].freeze

    FAIL2BAN_REGEX = Regexp.union(FAIL2BAN_LIST).freeze

    VERIFICATION_CODE_PATH = %r{\A/candidates/(signin(?:\.[^/]+)?|verify/[^/]+|schools/[^/]+/registration/sign-in)/?\z}
    VERIFICATION_LINK_PATH = %r{\A/candidates/verify/[^/]+/[^/]+/[^/]+/?\z}

    def self.verification_code_attempt?(req)
      (req.put? && req.path.match?(VERIFICATION_CODE_PATH)) ||
        (req.get? && req.path.match?(VERIFICATION_LINK_PATH))
    end

    unless ENV["SKIP_REQ_LIMITS"].to_s.in? %w[true yes 1]
      # Throttle candidate feedback submissions by IP (5rpm)
      throttle("candidates/feedbacks req/ip", limit: 5, period: 1.minute) do |req|
        req.ip if req.post? && req.path == "/candidates/feedbacks"
      end

      # Throttle candidate registration submissions by IP (5rpm)
      throttle("registrations/confirmation_email req/ip", limit: 3, period: 1.minute) do |req|
        req.ip if req.post? && req.path.match?(%r{registrations?\/confirmation(?:_email)?(?:\/resend)?(?:\.[^/]+)?/?\z})
      end
      # Share limits across all routes that exchange a six-digit code.
      throttle("candidates/verification_code req/ip", limit: 10, period: 1.minute) do |req|
        req.ip if verification_code_attempt?(req)
      end

      throttle("candidates/verification_code req/email", limit: 5, period: 15.minutes) do |req|
        if verification_code_attempt?(req)
          req.params.dig("candidates_verification_code", "email").to_s.strip.downcase.presence
        end
      end
    end

    if ENV["FAIL2BAN"].to_s.match? %r{\A\d+\z}
      FAIL2BAN_TIME = ENV["FAIL2BAN"].to_s.to_i.minutes.freeze

      blocklist("block hostile bots") do |req|
        Fail2Ban.filter("hostile-bots-#{req.ip}", maxretry: 0, findtime: 1.second, bantime: FAIL2BAN_TIME) do
          (
            FAIL2BAN_REGEX.match?(CGI.unescape(req.query_string)) ||
            FAIL2BAN_REGEX.match?(req.path)
          ).tap do |should_ban|
            if should_ban
              obscured_ip = req.ip.to_s.gsub(%r{\.\d+\.(\d+)\.}, ".***.***.")

              Rails.logger.info(
                <<~BAN_MESSAGE,
                  Banning IP: #{obscured_ip} for #{FAIL2BAN_TIME.to_i / 60} minutes
                  accessing #{req.path} with '#{req.query_string}'
                BAN_MESSAGE
              )
            end
          end
        end
      end
    end
  end

  # Fail open: if the cache-backed counters/bans are unavailable, report the
  # error and let the request through rather than 500ing every request.
  # Wraps the rule decisions (not #call) so downstream app errors are never swallowed.
  module FailOpenConfiguration
    %i[safelisted? blocklisted? throttled? tracked?].each do |method|
      define_method(method) do |request|
        super(request)
      rescue *TRANSIENT_REDIS_ERRORS, ActiveRecord::ActiveRecordError => e
        Sentry.capture_exception(e, level: :warning)
        false
      end
    end
  end
  Rack::Attack::Configuration.prepend(FailOpenConfiguration)
  Rack::Attack.cache.store = Rails.cache

  # Redirect to custom response for throttled requests
  Rack::Attack.throttled_responder = lambda do |_env|
    [301, { "Location" => '/429' }, []]
  end
end
