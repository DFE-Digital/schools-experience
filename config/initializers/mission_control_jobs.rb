unless Rails.env.development?
  basic_auth = lambda do |username, password|
    ActiveSupport::SecurityUtils.secure_compare(::Digest::SHA256.hexdigest(username), ::Digest::SHA256.hexdigest(ENV["SECURE_USERNAME"])) &
      ActiveSupport::SecurityUtils.secure_compare(::Digest::SHA256.hexdigest(password), ::Digest::SHA256.hexdigest(ENV["SECURE_PASSWORD"]))
  end

  MissionControl::Jobs::Engine.middleware.use Rack::Auth::Basic, &basic_auth
end
