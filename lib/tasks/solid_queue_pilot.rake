namespace :solid_queue_pilot do
  desc "Remove the school sync job from Sidekiq Cron after old Sidekiq pods are gone"
  task remove_sidekiq_sync_schools: :environment do
    job_name = "sync_schools_job"
    job = Sidekiq::Cron::Job.find(job_name)

    if job
      job.destroy
      puts "#{job_name} existed in Sidekiq Cron and has been removed"
    else
      puts "#{job_name} did not exist in Sidekiq Cron"
    end
  end
end
