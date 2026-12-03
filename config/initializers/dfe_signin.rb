Rails.application.config.x.oidc_issuer = ENV.fetch('DFE_SIGNIN_ISSUER') do
  "https://#{Rails.application.config.x.oidc_host}:443"
end
