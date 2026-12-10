require 'rails_helper'

RSpec.describe Rake::Task do
  describe 'solid_queue_pilot:remove_sidekiq_sync_schools' do
    before do
      Rails.application.load_tasks unless described_class.task_defined?('solid_queue_pilot:remove_sidekiq_sync_schools')
      task.reenable
    end

    let(:task) { described_class['solid_queue_pilot:remove_sidekiq_sync_schools'] }

    it 'removes the stored Sidekiq Cron job' do
      job = instance_double(Sidekiq::Cron::Job)
      allow(Sidekiq::Cron::Job).to receive(:find).with('sync_schools_job').and_return(job)
      allow(job).to receive(:destroy)

      expect { task.invoke }.to output(/sync_schools_job existed in Sidekiq Cron and has been removed/).to_stdout
      expect(job).to have_received(:destroy)
    end

    it 'is safe when the Sidekiq Cron job is already absent' do
      allow(Sidekiq::Cron::Job).to receive(:find).with('sync_schools_job').and_return(nil)

      expect { task.invoke }.to output(/sync_schools_job did not exist in Sidekiq Cron/).to_stdout
    end
  end
end
