require "sidekiq/web"

# Configured here rather than in config/routes.rb: routes can be reloaded (e.g. by specs calling
# Rails.application.reload_routes!), and re-adding middleware raises FrozenError once the engine's
# middleware stack is built, and would add duplicate Basic auth layers.
unless Rails.env.development?
  basic_auth = lambda do |username, password|
    ActiveSupport::SecurityUtils.secure_compare(::Digest::SHA256.hexdigest(username), ::Digest::SHA256.hexdigest(ENV["SECURE_USERNAME"])) &
      ActiveSupport::SecurityUtils.secure_compare(::Digest::SHA256.hexdigest(password), ::Digest::SHA256.hexdigest(ENV["SECURE_PASSWORD"]))
  end

  Sidekiq::Web.use Rack::Auth::Basic, &basic_auth
  MissionControl::Jobs::Engine.middleware.use Rack::Auth::Basic, &basic_auth
end
