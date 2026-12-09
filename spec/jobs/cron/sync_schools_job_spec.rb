require 'rails_helper'

describe Cron::SyncSchoolsJob, type: :job do
  it 'uses Solid Queue on the low-priority queue' do
    expect(described_class.queue_adapter).to be_a(ActiveJob::QueueAdapters::SolidQueueAdapter)
    expect(described_class.queue_name).to eq('low_priority')
  end

  describe '#perform' do
    let(:school_sync_instance) { instance_double(Bookings::SchoolSync, sync: true) }

    before do
      allow(Bookings::SchoolSync).to receive(:new).and_return(school_sync_instance)
    end

    subject! { described_class.new.perform } # rubocop:disable RSpec/LeadingSubject -- Job must run after the sync stub.

    specify 'calling perform should call Bookings::SchoolSync.new.sync' do
      expect(school_sync_instance).to have_received(:sync)
    end
  end
end
