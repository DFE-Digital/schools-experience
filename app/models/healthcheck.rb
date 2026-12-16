class Healthcheck
  include GitisAccess

  delegate :to_json, to: :to_h

  FUNCTIONAL_API_STATUS_CODES = %w[healthy degraded].freeze

  def deployment
    ENV.fetch('DEPLOYMENT_ID') { 'not set' }
  end

  def app_sha
    read_file "/etc/school-experience-sha"
  end

  def test_cache
    store = SolidCache::Store.new(namespace: "healthcheck")
    store.write("probe", true, expires_in: 1.minute) && store.read("probe") == true
  rescue ActiveRecord::ActiveRecordError, SystemCallError, IOError, Timeout::Error
    false
  end

  def test_postgresql
    ApplicationRecord.connection
    ApplicationRecord.connection.execute("SELECT 1") # NB as of Rails 7.2 the connection isn't actually established until a query is made
    ApplicationRecord.connected?
  rescue RuntimeError
    false
  end

  def test_gitis
    health = GetIntoTeachingApiClient::OperationsApi.new.health_check

    FUNCTIONAL_API_STATUS_CODES.any?(health.status)
  rescue Faraday::Error, GetIntoTeachingApiClient::ApiError
    false
  end

  def test_dfe_signin_api
    Schools::DFESignInAPI::Healthcheck.new.up?
  rescue StandardError, Rack::Timeout::RequestTimeoutException
    false
  end

  def to_h
    dfe_auth = test_dfe_signin_api
    gitis_api = test_gitis
    db = test_postgresql
    cache = test_cache

    is_healthy = dfe_auth && gitis_api && db && cache

    {
      deployment_id: deployment,
      app_sha: app_sha,
      dfe_auth: dfe_auth,
      gitis_api: gitis_api,
      db: db,
      cache: cache,
      healthy: is_healthy,
      status: is_healthy ? 'OK' : 'FAILING',
    }
  end

private

  def read_file(file)
    File.read(file).strip
  rescue Errno::ENOENT
    nil
  end
end
