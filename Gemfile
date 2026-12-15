source 'https://rubygems.org'
git_source(:github) { |repo| "https://github.com/#{repo}.git" }

ruby file: ".ruby-version"

# Bundle edge Rails instead: gem 'rails', github: 'rails/rails'
# concurrent-ruby version managed by Rails (activesupport ~> 1.0)
gem "concurrent-ruby"
gem 'rails', '~> 8.1'

gem 'json', '>= 2.3.0' # Fix for CVE-2020-10663

# Use postgresql as the database for Active Record
gem 'pg', '>= 0.18', '< 2.0'

# Take advantage of postgresql's full text indexing
gem 'pg_search'

# PostGIS adapter for Active Record
gem 'activerecord-postgis-adapter', '~> 11.1'
gem 'breasal'
gem 'geocoder'

# Use Puma as the app server
gem 'puma', '~> 8.0'

# Asset pipeline: Propshaft serves/digests assets; esbuild bundles JavaScript
# (jsbundling-rails) and Dart Sass compiles CSS (cssbundling-rails).
gem 'cssbundling-rails'
gem 'jsbundling-rails'
gem 'propshaft'

# Use ActiveStorage variant
# gem 'mini_magick', '~> 4.8'

# Install Semantic Logger, this is needed to make Logit.io work
gem 'amazing_print'

# NB: Do not update rails_semantic_logger to version 5 as it is not compatible with sidekiq 6.5.5
gem 'rails_semantic_logger', '~> 4.20', '< 5.0'

# Reduces boot times through caching; required in config/boot.rb
gem 'bootsnap', '>= 1.1.0', require: false

# NB: Do not update Sidekiq beyond version 6.5.5, as newer versions are incompatible
# with the Redis instance we are using on AKS
gem "sidekiq", "=6.5.5", "< 6.5.6"
gem "sidekiq-cron"

# Metrics
gem "webrick"
gem 'yabeda-http_requests'
gem 'yabeda-prometheus'
gem 'yabeda-puma-plugin'
gem 'yabeda-rails'
gem 'yabeda-sidekiq'

gem 'dotenv-rails', '>= 2.7.6'

gem 'govuk-components', '~> 6.0'
gem 'govuk_design_system_formbuilder', '~> 6.2'
gem 'notifications-ruby-client'

gem 'acts_as_list'
gem 'daemons'

# Pinned to < 3 until Sidekiq is upgraded to 7.x. Sidekiq 6.5.5's scheduler
# calls ConnectionPool::TimedStack#pop with a positional arg, which
# connection_pool 3.0 made keyword-only (raises ArgumentError otherwise).
gem "connection_pool", "< 3"
gem "redis", "~> 4.7"
gem "solid_cache", "~> 1.0"
gem "mission_control-jobs", "~> 1.3"

gem 'kaminari'

gem "dfe-analytics", github: "DFE-Digital/dfe-analytics", tag: "v1.16.4"
gem 'dfe-autocomplete', require: 'dfe/autocomplete', github: 'DFE-Digital/dfe-autocomplete', tag: 'v1.0.0'
gem 'dfe-wizard', require: 'dfe/wizard', github: 'DFE-Digital/dfe-wizard', tag: 'v1.0.0'
gem 'dfe-reference-data', require: 'dfe/reference_data', github: 'DFE-Digital/dfe-reference-data', tag: 'v3.10.2'
# dfe-reference-data requires parser/current but doesn't declare it, so it must be
# available without the development/test groups (previously only pulled in by rubocop)
gem 'parser'

gem "multi_json"

gem "rolify"

gem 'phonelib'
gem 'sentry-rails'
gem 'sentry-ruby'
gem 'sentry-sidekiq'

gem 'rack-attack'
gem 'rack-rewrite'
gem 'rack-timeout'

gem 'openid_connect'
gem 'uk_postcode'

gem 'addressable'
gem 'faraday'
gem 'faraday-retry'

gem 'ice_cube'

gem 'activerecord-import'

gem "validates_timeliness", '~> 8'

gem "get_into_teaching_api_client_faraday", '>= 4.3.8', github: "DFE-Digital/get-into-teaching-api-ruby-client", require: "api/client"

# See https://github.com/mikel/mail/pull/1439
gem 'net-smtp', require: false

# Ignore cloudfront IPs when getting customer IP address
gem 'actionpack-cloudfront', '>= 1.2.0'

gem 'invisible_captcha', '>= 2.0.0'
gem 'meta-tags', '~> 2.22'

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem 'tzinfo-data', platforms: %i[mingw mswin x64_mingw jruby]

gem 'benchmark'
gem 'hashids'
gem 'irb'
gem 'mutex_m'
gem 'ostruct'
gem 'reline'

group :development, :test do
  # Call 'byebug' anywhere in the code to stop execution and get a debugger console
  gem 'byebug', platforms: %i[mri mingw x64_mingw]

  gem 'rubocop-govuk', require: false
  gem 'rubocop-rails-omakase', require: false

  # Debugging
  gem 'pry-byebug'
  gem 'pry-rails'

  # Testing framework
  gem 'factory_bot_rails', '>= 6.2.0'
  gem 'rspec_junit_formatter'
  gem 'rspec-rails', '~> 8.1'
  gem 'rspec-sonarqube-formatter'

  gem 'brakeman', '>= 6.0.1'

  gem 'bullet'

  gem 'parallel_tests'
end

group :development do
  # Access an interactive console on exception pages or by calling 'console' anywhere in the code.
  gem 'listen', '>= 3.8.0'
  gem 'web-console', '>= 4.2.0'

  # Spring speeds up development by keeping your application running in the background. Read more: https://github.com/rails/spring
  gem 'spring'
  gem 'spring-commands-rspec'

  # Manage multiple processes i.e. web server and webpack
  gem 'foreman'
  gem 'rails-erd'
end

group :test do
  # Adds support for Capybara system testing and selenium
  gem 'capybara', '>= 3.38.0'

  gem 'selenium-webdriver'

  gem 'cucumber', '>= 9.2.1'
  gem 'cucumber-rails', '>= 3.1.1', require: false
  gem 'database_cleaner'

  gem 'rails-controller-testing', '>= 1.0.5'
  gem "rspec-json_expectations", "~> 2.2"
  gem 'rubocop-capybara', '~> 3.1'
  gem 'rubocop-factory_bot', '~> 2.28'
  gem 'rubocop-rspec', '~> 3.5'
  gem 'shoulda-matchers', '~> 8.0'

  gem 'capybara-screenshot'
  gem 'drb'
  gem 'simplecov', require: false
  gem 'webmock'
end

gem "solid_queue", "~> 1.7"
