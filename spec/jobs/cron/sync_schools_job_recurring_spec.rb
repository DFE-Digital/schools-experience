require 'rails_helper'

RSpec.describe Cron::SyncSchoolsJob do
  let(:recurring_schedules) do
    YAML.safe_load_file(Rails.root.join('config/recurring.yml'), aliases: true)
  end
  let(:sidekiq_schedules) do
    YAML.safe_load_file(Rails.root.join('config/schedule.yml'), aliases: true)
  end
  let(:sidekiq_environments) { %w[development review servertest staging production] }

  it 'schedules the school sync job only once in Solid Queue' do
    expect(sidekiq_schedules.values.map { |schedule| schedule['class'] })
      .not_to include('Cron::SyncSchoolsJob')

    sync_schedules = sidekiq_environments.flat_map do |environment|
      recurring_schedules.fetch(environment).values.select do |schedule|
        schedule['class'] == 'Cron::SyncSchoolsJob'
      end
    end

    expect(sync_schedules.size).to eq(sidekiq_environments.size)
    expect(sync_schedules).to all(include(
      'queue' => 'low_priority',
      'schedule' => '30 7 * * * UTC'
    ))
  end

  it 'cleans up finished jobs hourly in every worker environment' do
    cleanup_schedules = sidekiq_environments.map do |environment|
      recurring_schedules.fetch(environment).fetch('clear_solid_queue_finished_jobs')
    end

    expect(cleanup_schedules).to all(include(
      'command' => 'SolidQueue::Job.clear_finished_in_batches(sleep_between_batches: 0.3)',
      'schedule' => 'every hour at minute 12'
    ))
    expect(Rails.application.config.solid_queue.clear_finished_jobs_after).to eq(1.day)
  end
end
