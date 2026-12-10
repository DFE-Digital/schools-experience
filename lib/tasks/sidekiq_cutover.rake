# Temporary tooling for the Sidekiq to Solid Queue cutover; removed in PR 4.
namespace :sidekiq_cutover do
  SIDEKIQ_CRON_JOB_NAMES = %w[
    sync_schools_job
    heart_beat_job
    identify_closed_schools_job
    send_tomorrow_reminders_job
    send_next_week_reminders_job
    add_availability_job
    send_entity_table_checks_to_bigquery
  ].freeze

  desc "Remove every old Sidekiq Cron entry from Redis after old Sidekiq pods are gone"
  task remove_sidekiq_cron_jobs: :environment do
    SIDEKIQ_CRON_JOB_NAMES.each do |job_name|
      job = Sidekiq::Cron::Job.find(job_name)

      if job
        job.destroy
        puts "#{job_name} existed in Sidekiq Cron and has been removed"
      else
        puts "#{job_name} did not exist in Sidekiq Cron"
      end
    end

    remaining = SIDEKIQ_CRON_JOB_NAMES.select { |job_name| Sidekiq::Cron::Job.find(job_name) }
    abort "Still scheduled in Sidekiq Cron: #{remaining.join(', ')}" if remaining.any?
  end
end

namespace :sidekiq_drain do
  desc "Print remaining Sidekiq work and exit non-zero if any remains"
  task status: :environment do
    counts = {
      "default queue" => Sidekiq::Queue.new("default").size,
      "analytics queue" => Sidekiq::Queue.new("analytics").size,
      "retry set" => Sidekiq::RetrySet.new.size,
      "scheduled set" => Sidekiq::ScheduledSet.new.size,
      "busy workers" => Sidekiq::Workers.new.size,
    }

    counts.each { |name, count| puts "#{name}: #{count}" }

    if counts.values.sum.positive?
      abort "Sidekiq is not drained"
    else
      puts "Sidekiq is drained"
    end
  end
end
