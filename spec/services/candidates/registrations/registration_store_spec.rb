require 'rails_helper'

describe Candidates::Registrations::RegistrationStore do
  include ActiveSupport::Testing::TimeHelpers

  subject { described_class.instance }

  after { travel_back }

  let(:cache) { Rails.application.config.x.registration_cache }

  let :session do
    FactoryBot.build :registration_session, uuid: 'sekret'
  end

  describe '#store!' do
    before do
      subject.store! session
    end

    it 'stores the session as json under its uuid' do
      expect(cache.read('sekret')).to eq session.to_json
    end

    it 'keeps the session for a day' do
      travel 23.hours
      expect(subject.has_registration?('sekret')).to be true
      travel 2.hours
      expect(subject.has_registration?('sekret')).to be false
    end

    it 'raises rather than reporting success when the write fails' do
      allow(cache).to receive(:write).and_raise(ActiveRecord::ConnectionNotEstablished)
      expect { subject.store! session }.to raise_error(ActiveRecord::ConnectionNotEstablished)
    end
  end

  describe '#store! with a blank key' do
    before do
      allow(session).to receive(:uuid).and_return(nil)
    end

    it 'raises an error' do
      expect { subject.store! session }.to \
        raise_error(described_class::NoKey).with_message \
          "`registration_session#uuid` can't be blank"
    end
  end

  describe '#get!' do
    before do
      subject.store! session
    end

    let :returned do
      subject.retrieve! 'sekret'
    end

    it 'raises when the key is not found' do
      expect { subject.retrieve! 'missing' }.to raise_error \
        described_class::SessionNotFound
    end

    it 'returns the session when the key is found' do
      expect(returned).to eq session
    end

    it 'raises once the session has expired' do
      travel 25.hours
      expect { subject.retrieve! 'sekret' }.to raise_error \
        described_class::SessionNotFound
    end

    it 'preserves date times when deserializing' do
      expect(returned.placement_preference.created_at.to_i).to \
        eq session.placement_preference.created_at.to_i
    end
  end

  describe '#delete!' do
    before do
      subject.store! session
    end

    context 'when key does not exist' do
      it 'raises' do
        expect { subject.delete! 'missing' }.to raise_error \
          described_class::SessionNotFound
      end
    end

    context 'when key does exist' do
      before do
        subject.delete! "sekret"
      end

      it 'removes the registration' do
        expect(cache.read('sekret')).to be_nil
      end

      it 'raises if deleted again' do
        expect { subject.delete! 'sekret' }.to raise_error \
          described_class::SessionNotFound
      end
    end

    context 'when the registration has expired' do
      it 'raises' do
        travel 25.hours
        expect { subject.delete! 'sekret' }.to raise_error \
          described_class::SessionNotFound
      end
    end
  end

  describe '#has_registration?' do
    before do
      subject.store! session
    end

    context 'when registration does not exist' do
      it 'returns false' do
        expect(subject.has_registration?('bad-uuid')).to be false
      end
    end

    context 'when there is no uuid' do
      it 'returns false' do
        expect(subject.has_registration?(nil)).to be false
      end
    end

    context 'when registration exists' do
      it 'returns true' do
        expect(subject.has_registration?(session.uuid)).to be true
      end
    end
  end

  describe '#with_lock' do
    let(:use_transactional_tests) { false }
    let(:uuid) { SecureRandom.uuid }

    it 'blocks concurrent work on the same registration but not other registrations' do
      subject.with_lock(uuid) do
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do |connection|
            connection.transaction do
              connection.execute("SET LOCAL lock_timeout = '100ms'")

              expect(subject.with_lock('another-registration') { :allowed }).to eq(:allowed)
              expect {
                subject.with_lock(uuid) { raise 'Concurrent access was allowed' }
              }.to raise_error(ActiveRecord::LockWaitTimeout)
            end
          end
        end.value
      end
    end

    it 'releases the lock after an error' do
      expect {
        subject.with_lock(uuid) { raise 'Submission failed' }
      }.to raise_error('Submission failed')

      result = Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do |connection|
          connection.transaction do
            connection.execute("SET LOCAL lock_timeout = '100ms'")
            subject.with_lock(uuid) { :allowed }
          end
        end
      end.value

      expect(result).to eq(:allowed)
    end
  end
end
