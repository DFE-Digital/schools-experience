# Reads and writes registration sessions in Solid Cache under their UUID.
# Each write sets a one-day expiry, but Solid Cache's max_age (config/cache.yml)
# counts from the first write and can evict a registration earlier.
module Candidates
  module Registrations
    class RegistrationStore
      include Singleton

      class SessionNotFound < StandardError; end

      class NoKey < StandardError; end

      def initialize
        @ttl = 1.day
        @cache = Rails.application.config.x.registration_cache
      end

      def store!(registration_session)
        key = registration_session.uuid

        if key.blank?
          raise NoKey, "`registration_session#uuid` can't be blank"
        end

        @cache.write(key, serialize(registration_session), expires_in: @ttl)
      end

      def retrieve!(uuid)
        value = @cache.read(uuid)
        raise SessionNotFound unless value

        deserialize(value)
      end

      # If we're trying to delete keys that no longer exist we're probably
      # doing something wrong and should find out!
      def delete!(uuid)
        raise SessionNotFound unless delete(uuid)

        true
      end

      def has_registration?(uuid)
        uuid.present? && @cache.exist?(uuid)
      end

      # Serialize confirmation and notification delivery for one registration.
      # A transaction-scoped lock is released even when the process fails.
      def with_lock(uuid)
        ActiveRecord::Base.connection_pool.with_connection do |connection|
          connection.transaction do
            key = connection.quote("registration:#{uuid}")
            connection.execute("SELECT pg_advisory_xact_lock(hashtextextended(#{key}, 0))")
            yield
          end
        end
      end

    private

      # Solid Cache removes expired rows lazily, so deleting one still reports
      # success; only a live entry counts as deleted.
      def delete(uuid)
        live = has_registration?(uuid)
        @cache.delete(uuid) && live
      end

      def serialize(session)
        session.to_json
      end

      def deserialize(value)
        RegistrationSession.new JSON.parse(value)
      end
    end
  end
end
