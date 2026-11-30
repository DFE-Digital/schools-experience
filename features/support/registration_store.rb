# Registration sessions are stored under their UUID, which only appears in the
# confirmation email. Record the keys written so steps can follow the link.
module RegistrationStoreKeys
  PREFIX = "#{Rails.env}:registrations:".freeze

  def self.written
    @written ||= []
  end

  ActiveSupport::Notifications.subscribe("cache_write.active_support") do |event|
    key = event.payload[:key].to_s
    written << key.delete_prefix(PREFIX) if key.start_with?(PREFIX)
  end
end

Before { RegistrationStoreKeys.written.clear }
