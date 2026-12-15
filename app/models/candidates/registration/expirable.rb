module Candidates
  class Registration
    module Expirable
      extend ActiveSupport::Concern

      LIFETIME = 24.hours

      included do
        scope :expired, -> { where(expires_at: ...Time.current) }
        scope :unexpired, -> { where(expires_at: Time.current..) }

        before_validation :touch_expiry
      end

      def expired?
        expires_at.past?
      end

      def touch_expiry
        self.expires_at = LIFETIME.from_now
      end
    end
  end
end
