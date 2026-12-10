# Solid Queue pilot runbook

## Confirmation email retries

`SendEmailConfirmationJob` inherits `ApplicationJob`'s three total attempts with `:polynomially_longer` delays (about 3 seconds, then 18 seconds). Sidekiq previously applied its own retry policy after those Active Job attempts; Solid Queue records the final failure for inspection and manual retry instead. This makes the pilot's automatic retry window shorter, which is accepted because candidates can request another confirmation email.

## Cut over the school sync schedule

Before deploying to production, Infrastructure must confirm database capacity and connection headroom for the web, Sidekiq, and Solid Queue workloads.

The web and Sidekiq pools use 5 connections per replica. For a conservative Solid Queue ceiling, count the supervisor plus its two worker processes, dispatcher, and scheduler: five processes at a pool size of 6, or 30 connections per replica. This gives configured application totals of 40 in development, 40 in review, 45 in staging, and 50 in production. These are maximum configured pools, not measured simultaneous usage; Infrastructure must confirm the total against the database limit and other consumers before production.

1. Deploy the application and the `solid_queue_worker`. Terraform makes the worker depend on `web_application`, so the web deployment completes its startup migrations before the worker starts. A brief overlap during the rolling deploy is safe because `Bookings::SchoolSync#sync` is idempotent.
2. Wait until the application rollout is complete and every old-image Sidekiq pod has terminated. Old pods still load the previous `config/schedule.yml` and can re-register the Redis entry on startup, so do not run the cleanup while any old pod can restart.
3. Run the following in a production application container after the old Sidekiq pods are gone. It removes the persisted Sidekiq Cron entry and is safe to repeat; its output says whether the entry existed:

   ```sh
   bundle exec rake solid_queue_pilot:remove_sidekiq_sync_schools
   ```

4. Confirm the old Redis entry is gone:

   ```sh
   bundle exec rails runner 'abort "sync_schools_job is still scheduled" if Sidekiq::Cron::Job.find("sync_schools_job")'
   ```

5. At the next scheduled run, confirm one `Cron::SyncSchoolsJob` is enqueued and completes in Solid Queue, and that there is no corresponding Sidekiq Cron entry.

The existing Sidekiq Cron 2.4.0 schedule is evaluated in UTC. The Solid Queue schedule explicitly uses `07:30 UTC` to preserve that instant; it is 07:30 in winter and 08:30 in British Summer Time.

Solid Queue stores its queue in Postgres and adds no Redis queue. The confirmation job still enqueues `Notify::EmailJob` through the global Sidekiq adapter, so the worker uses the existing shared Redis configuration for that follow-on email.

## Worker health and job dashboard

The Solid Queue deployment uses the exec probe `pgrep -f solid-queue-worker` for Kubernetes startup and liveness checks, matching Apply and Manage. Solid Queue 1.7.2 sets worker process titles to `solid-queue-worker(1.7.2): ...` in the default fork mode used by `bin/jobs`. If no worker process is found and the probe failure threshold is reached, Kubernetes restarts the container. This checks process presence, not whether the workers can reach the database or make progress.

The public `/healthchecks/solidqueue.txt` endpoint is the deeper dependency check. It returns HTTP 200 when at least one Worker, Dispatcher and Scheduler has a recent `SolidQueue::Process` heartbeat within `SolidQueue.process_alive_threshold` (five minutes by default). Its JSON `checks` object identifies any missing or stale process. A failing queue check returns HTTP 503. This endpoint is not wired to the worker exec probe or `/check`; `/check` remains the independent web-readiness endpoint, so a queue failure does not remove web traffic.

Mission Control is available at `/jobs` outside production and uses the same basic authentication as Sidekiq Web. It shows Solid Queue jobs only; use Sidekiq Web for jobs that remain on Sidekiq. The confirmation job stores its UUID and host under named arguments so Mission Control can redact both in its argument and raw-data views. Job arguments are also disabled in Active Job logs.

## Rollback

1. Stop the Solid Queue worker so its scheduler cannot add more school-sync jobs.
2. Deploy rollback code that removes the two Solid Queue opt-ins and restores the Sidekiq schedule, while keeping the confirmation job able to read its named Solid Queue arguments.
3. Inspect jobs already stored in Solid Queue. Drain them by temporarily running `SOLID_QUEUE_SKIP_RECURRING=true bundle exec bin/jobs`, or manually re-enqueue the required work through Sidekiq. Confirm completion before removing the worker or deleting any queue records.
4. Remove the worker only after queued and in-progress records have been handled. Keep the Solid Queue tables; reverting code does not move jobs between systems.
