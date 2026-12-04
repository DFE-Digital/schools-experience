require 'rails_helper'

# The suite normally uses in-memory stores (config/initializers/session_store.rb),
# so these examples exercise the real Solid Cache stores used outside test.
describe SolidCache::Store do
  include ActiveSupport::Testing::TimeHelpers

  let(:builder) { Rails.application.config.x.cache_store_builder }
  let(:store) { builder.call("solid-spec", in_memory: false) }

  after { travel_back }

  describe 'cache entries' do
    it 'round trips the types held in the session' do
      payload = {
        'string' => 'value',
        'date' => Date.new(2026, 1, 2),
        'time' => Time.zone.local(2026, 1, 2, 3, 4, 5),
        'nested' => { 'gitis_contact' => { 'firstname' => 'A', 'birthdate' => Date.new(1990, 5, 6) } },
        symbol: :symbol
      }

      store.write('k', payload)

      expect(store.read('k')).to eq payload
    end

    it 'stores payloads far larger than a cookie' do
      value = 'x' * 2.megabytes

      store.write('big', value)

      expect(store.read('big')).to eq value
    end

    it 'stops returning entries once expired' do
      store.write('short', 'v', expires_in: 1.hour)
      travel 2.hours

      expect(store.read('short')).to be_nil
    end

    it 'keeps stores with different namespaces separate' do
      store.write('same', 'a')
      other = builder.call("solid-spec-other", in_memory: false)

      expect(other.read('same')).to be_nil
    end

    it 'raises storage errors rather than reporting a miss' do
      allow(SolidCache::Entry).to receive(:read_multi).and_raise(ActiveRecord::ConnectionNotEstablished)

      expect { store.read('k') }.to raise_error(ActiveRecord::ConnectionNotEstablished)
    end

    it 'rolls back registration writes with the primary database transaction' do
      registrations = builder.call('registrations-transaction', in_memory: false)
      registrations.write('uuid', 'incomplete')

      ActiveRecord::Base.transaction(requires_new: true) do
        registrations.write('uuid', 'completed')
        raise ActiveRecord::Rollback
      end

      expect(registrations.read('uuid')).to eq('incomplete')
    end
  end

  describe 'session middleware' do
    let(:app) do
      inner = lambda do |env|
        session = env['rack.session']
        session[:count] = session.fetch(:count, 0) + 1 unless env['PATH_INFO'] == '/logout'
        session.destroy if env['PATH_INFO'] == '/logout'
        [200, { 'content-type' => 'text/plain' }, [session[:count].to_s]]
      end

      stack = ActionDispatch::Session::CacheStore.new(
        inner, cache: store, key: 'schoolex-session', expire_after: 1.hour, same_site: :lax
      )
      ActionDispatch::Cookies.new(stack)
    end

    let(:request) { Rack::MockRequest.new(app) }

    def cookie(response) = response.headers['set-cookie'].to_s.split(';').first

    it 'persists session data server side, keyed by the cookie' do
      first = request.get('/')
      second = request.get('/', 'HTTP_COOKIE' => cookie(first))

      expect(first.body).to eq '1'
      expect(second.body).to eq '2'
      expect(first.headers['set-cookie']).to match(/samesite=lax/i)
    end

    it 'starts afresh when the session has expired' do
      first = request.get('/')
      travel 2.hours

      expect(request.get('/', 'HTTP_COOKIE' => cookie(first)).body).to eq '1'
    end

    it 'starts afresh after logout destroys the session' do
      first = request.get('/')
      request.get('/logout', 'HTTP_COOKIE' => cookie(first))

      expect(request.get('/', 'HTTP_COOKIE' => cookie(first)).body).to eq '1'
    end

    it 'ignores a tampered cookie' do
      expect(request.get('/', 'HTTP_COOKIE' => 'schoolex-session=tampered').body).to eq '1'
    end
  end

  describe 'cache clearing' do
    it 'clears every namespace, so namespaces do not isolate against a clear' do
      other = builder.call("solid-spec-other", in_memory: false)
      store.write('a', 1)
      other.write('b', 2)

      store.clear

      expect(other.read('b')).to be_nil
    end

    it 'is not what the app wires the API client or Rails.cache to' do
      expect(Rails.application.config.x.api_client_cache_store).not_to be_a(described_class)
      expect(Rails.cache).not_to be_a(described_class)
    end

    it 'leaves real Solid Cache sessions and registrations intact when the API client invalidates its cache' do
      sessions = builder.call('session-real', in_memory: false)
      registrations = builder.call('registrations-real', in_memory: false)
      api_cache = ActiveSupport::Cache::MemoryStore.new

      sessions.write('session-id', 'data')
      registrations.write('uuid', 'registration')

      conn = Faraday.new(url: 'https://api.example.com') do |f|
        f.request :invalidate_cache, store: api_cache, base_path: ''
        f.adapter :test do |stub|
          stub.post('/api/teaching_events') { [200, {}, ''] }
          stub.put('/api/teaching_events') { [200, {}, ''] }
        end
      end

      %i[post put].each do |verb|
        api_cache.write('http-cache', 'response')
        conn.public_send(verb, '/api/teaching_events')

        expect(api_cache.read('http-cache')).to be_nil
        expect(sessions.read('session-id')).to eq 'data'
        expect(registrations.read('uuid')).to eq 'registration'
      end
    end
  end

  describe 'max_age eviction' do
    let(:max_age) { store.max_age }

    def expire!
      SolidCache::Entry.expire(10, max_age: max_age, max_entries: nil, max_size: nil)
    end

    it 'is configured above the longest stored lifetime' do
      expect(max_age).to eq 2.days.to_i
    end

    it 'does not reset created_at when an entry is rewritten' do
      store.write('rewritten', 'v1', expires_in: 1.day)
      travel 47.hours
      store.write('rewritten', 'v2', expires_in: 1.day)
      travel 2.hours
      expire!

      # Still within its own expires_in, but removed because max_age counts
      # from the first write.
      expect(store.read('rewritten')).to be_nil
    end
  end
end
