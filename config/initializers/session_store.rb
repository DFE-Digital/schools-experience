# Sessions and unfinished candidate registrations are cached in Solid Cache,
# which stores them in the primary database. Each use gets its own store
# instance and namespace, but they share one solid_cache_entries table, so
# eviction (config/cache.yml) and a cache clear apply to all of them. In deployed
# environments Rails.cache and the API client cache use this same table.
#
# Storage errors are raised rather than logged and ignored: a failed session or
# registration write must not look like a successful one.
raise_storage_errors = ->(method:, returning:, exception:) { raise exception }

# Solid Cache's expiry thread uses the shared, transaction-locked test
# connection, so specs default to an in-memory store;
# spec/solid_cache/store_spec.rb covers the real Solid Cache stores.
build_store = lambda do |name, in_memory: Rails.env.test?|
  namespace = "#{Rails.env}:#{name}"

  if in_memory
    ActiveSupport::Cache::MemoryStore.new(namespace: namespace)
  else
    ActiveSupport::Cache.lookup_store(
      :solid_cache_store,
      namespace: namespace,
      error_handler: raise_storage_errors
    )
  end
end

Rails.application.config.x.cache_store_builder = build_store
Rails.application.config.x.session_cache = build_store.call("session")
Rails.application.config.x.registration_cache = build_store.call("registrations")

# Cookie name, same_site and expire_after are set per environment in
# config/environments; only the backing cache is added here.
Rails.application.config.session_options[:cache] = Rails.application.config.x.session_cache
