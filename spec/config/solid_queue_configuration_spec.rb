require 'rails_helper'

RSpec.describe 'Solid Queue configuration' do # rubocop:disable RSpec/DescribeClass
  let(:environments) { %w[development review servertest staging production] }
  let(:queue_config) { YAML.safe_load_file(Rails.root.join('config/queue.yml'), aliases: true) }
  let(:recurring_config) { YAML.safe_load_file(Rails.root.join('config/recurring.yml'), aliases: true) }

  def served_queues(environment)
    queue_config.fetch(environment).fetch('workers').flat_map { |worker| Array(worker['queues']) }
  end

  describe 'adapter' do
    it 'selects Solid Queue globally in production, which staging and servertest inherit' do
      expect(Rails.root.join('config/environments/production.rb').read)
        .to include('config.active_job.queue_adapter = :solid_queue')
      expect(Rails.root.join('config/environments/staging.rb').read).not_to include('queue_adapter')
      expect(Rails.root.join('config/environments/servertest.rb').read).not_to include('queue_adapter')
    end

    it 'does not let any job class choose its own adapter' do
      overrides = Dir[Rails.root.join('app/jobs/**/*.rb')].select { |file| File.read(file).include?('queue_adapter') }

      expect(overrides).to be_empty
    end
  end

  describe 'queue coverage' do
    it 'serves every queue used by application and DfE Analytics jobs in every environment' do
      Rails.application.eager_load!
      job_classes = ApplicationJob.descendants + DfE::Analytics::AnalyticsJob.descendants
      used = job_classes.map { |job| job.new.queue_name.to_s }.uniq
      used << DfE::Analytics.config.queue.to_s

      environments.each do |environment|
        missing = used - served_queues(environment)

        expect(missing).to be_empty, "#{environment} does not serve #{missing.join(', ')}"
      end
    end

    it 'serves default ahead of analytics' do
      queues = served_queues('production')

      expect(queues.index('default')).to be < queues.index('analytics')
    end
  end

  describe 'recurring tasks' do
    let(:expected_schedules) do
      {
        'sync_schools' => ['Cron::SyncSchoolsJob', '30 7 * * * UTC'],
        'identify_closed_schools' => ['Cron::IdentifyClosedSchoolsJob', '0 9 * * 1 UTC'],
        'reminders_tomorrow' => ['Cron::Reminders::TomorrowJob', '30 9 * * * UTC'],
        'reminders_next_week' => ['Cron::Reminders::NextWeekJob', '35 9 * * * UTC'],
        'reminders_add_availability' => ['Cron::Reminders::AddAvailabilityJob', '40 9 * * * UTC'],
        'entity_table_checks' => ['DfE::Analytics::EntityTableCheckJob', '30 0 * * * UTC'],
      }
    end

    it 'defines every job once, in UTC, in every environment' do
      environments.each do |environment|
        tasks = recurring_config.fetch(environment)

        expected_schedules.each do |name, (job_class, schedule)|
          expect(tasks.fetch(name)).to include('class' => job_class, 'schedule' => schedule)
        end
      end
    end

    it 'resolves each class, serves its queue and parses its schedule' do
      environments.each do |environment|
        recurring_config.fetch(environment).each_value do |task|
          expect(Fugit.parse(task['schedule'])).to be_present
          next unless task['class']

          expect(task['class'].constantize).to be < ActiveJob::Base
          expect(served_queues(environment)).to include(task['queue'])
        end
      end
    end

    it 'no longer uses Sidekiq Cron' do
      expect(Rails.root.join('config/schedule.yml')).not_to exist
    end

    it 'cleans up finished jobs hourly in every worker environment' do
      cleanup_schedules = environments.map do |environment|
        recurring_config.fetch(environment).fetch('clear_solid_queue_finished_jobs')
      end

      expect(cleanup_schedules).to all(include(
        'command' => 'SolidQueue::Job.clear_finished_in_batches(sleep_between_batches: 0.3)',
        'schedule' => 'every hour at minute 12'
      ))
      expect(Rails.application.config.solid_queue.clear_finished_jobs_after).to eq(1.day)
    end
  end
end
