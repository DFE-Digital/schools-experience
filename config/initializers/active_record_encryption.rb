# Derive the encryption keys from secret_key_base so no extra configuration is
# needed in any environment. Rotating secret_key_base makes existing encrypted
# values unreadable, which is acceptable as registrations expire within 24 hours.
Rails.application.config.after_initialize do
  generator = ActiveSupport::KeyGenerator.new(Rails.application.secret_key_base, iterations: 1000)
  encryption = ActiveRecord::Encryption.config

  encryption.primary_key = generator.generate_key('active_record_encryption.primary_key', 32).unpack1('H*')
  encryption.deterministic_key = generator.generate_key('active_record_encryption.deterministic_key', 32).unpack1('H*')
  encryption.key_derivation_salt = generator.generate_key('active_record_encryption.key_derivation_salt', 32).unpack1('H*')
end
