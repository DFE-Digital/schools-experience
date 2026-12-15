# Keys come from the environment in deployed environments (see
# docs/documents/adr-0001-solid-queue-and-solid-cache.md, Amendment 4).
# Development and test use fixed, non-secret keys.
encryption = Rails.application.config.active_record.encryption

if Rails.env.local?
  encryption.primary_key = 'development-primary-key'
  encryption.deterministic_key = 'development-deterministic-key'
  encryption.key_derivation_salt = 'development-key-derivation-salt'
else
  encryption.primary_key = ENV['ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY']
  encryption.deterministic_key = ENV['ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY']
  encryption.key_derivation_salt = ENV['ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT']
end
