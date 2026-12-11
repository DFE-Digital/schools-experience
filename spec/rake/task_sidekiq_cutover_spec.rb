require 'rails_helper'

RSpec.describe Rake::Task do
  before { Rails.application.load_tasks unless described_class.task_defined?('sidekiq_drain:status') }

  describe 'sidekiq_cutover:remove_sidekiq_cron_jobs' do
    let(:task) { described_class['sidekiq_cutover:remove_sidekiq_cron_jobs'] }
    let(:names) do
      %w[sync_schools_job heart_beat_job identify_closed_schools_job send_tomorrow_reminders_job
         send_next_week_reminders_job add_availability_job send_entity_table_checks_to_bigquery]
    end

    before { task.reenable }

    it 'removes every stored Sidekiq Cron job' do
      stored = names.dup
      allow(Sidekiq::Cron::Job).to receive(:find) do |name|
        next unless stored.include?(name)

        instance_double(Sidekiq::Cron::Job).tap { |job| allow(job).to receive(:destroy) { stored.delete(name) } }
      end

      expect { task.invoke }.to output(/heart_beat_job existed in Sidekiq Cron and has been removed/).to_stdout
      expect(stored).to be_empty
    end

    it 'is safe when the entries are already absent' do
      allow(Sidekiq::Cron::Job).to receive(:find).and_return(nil)

      expect { task.invoke }.to output(/sync_schools_job did not exist in Sidekiq Cron/).to_stdout
    end

    it 'fails if an entry is still present after removal' do
      stubborn = instance_double(Sidekiq::Cron::Job, destroy: true)
      allow(Sidekiq::Cron::Job).to receive(:find).and_return(nil)
      allow(Sidekiq::Cron::Job).to receive(:find).with('heart_beat_job').and_return(stubborn)

      expect { task.invoke }.to raise_error(SystemExit).and output(/Still scheduled/).to_stderr.and output(/existed/).to_stdout
    end
  end

  describe 'sidekiq_drain:status' do
    let(:task) { described_class['sidekiq_drain:status'] }
    let(:empty) { instance_double(Sidekiq::Queue, size: 0) }

    before do
      task.reenable
      allow(Sidekiq::Queue).to receive(:new).and_return(empty)
      allow(Sidekiq::RetrySet).to receive(:new).and_return(empty)
      allow(Sidekiq::ScheduledSet).to receive(:new).and_return(empty)
      allow(Sidekiq::Workers).to receive(:new).and_return(empty)
    end

    it 'succeeds when everything is empty' do
      expect { task.invoke }.to output(/Sidekiq is drained/).to_stdout
    end

    it 'exits non-zero while work remains' do
      allow(Sidekiq::RetrySet).to receive(:new).and_return(instance_double(Sidekiq::RetrySet, size: 2))

      expect { task.invoke }.to raise_error(SystemExit).and output(/retry set: 2/).to_stdout.and output(/not drained/).to_stderr
    end
  end
end
