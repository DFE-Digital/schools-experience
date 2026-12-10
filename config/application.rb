require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
# require "active_storage/engine"
require "action_controller/railtie"
# require "action_mailer/railtie"
# require "action_mailbox/engine"
# require "action_text/engine"
require "action_view/railtie"
# require "action_cable/engine"
require "rails/test_unit/railtie"

require "prometheus/client/data_stores/direct_file_store"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

# Setup Prometheus store
PROMETHEUS_DIR = "/tmp/prometheus".freeze

# Needs to clear before initializing.
Dir["#{PROMETHEUS_DIR}/*.bin"].each do |file_path|
  File.unlink(file_path)
end

file_store = Prometheus::Client::DataStores::DirectFileStore.new(dir: PROMETHEUS_DIR)
Prometheus::Client.config.data_store = file_store

module SchoolExperience
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    config.time_zone = "London"
    config.solid_queue.clear_finished_jobs_after = 1.day
    config.mission_control.jobs.adapters = [:solid_queue]
    config.mission_control.jobs.filter_arguments = %w[registration_uuid host]
    config.mission_control.jobs.http_basic_auth_user = ENV["SECURE_USERNAME"]
    config.mission_control.jobs.http_basic_auth_password = ENV["SECURE_PASSWORD"]
    config.mission_control.jobs.http_basic_auth_enabled = !Rails.env.development?
    # config.eager_load_paths << Rails.root.join("extras")

    config.add_autoload_paths_to_load_path = false
    config.exceptions_app = routes
    config.active_model.i18n_customize_full_message = true
  end
end
