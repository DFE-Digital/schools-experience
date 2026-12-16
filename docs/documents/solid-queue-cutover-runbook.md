# Solid Queue cutover runbook

All Active Jobs, all scheduled jobs and the DfE Analytics queue run on Solid Queue in the primary database. PR 4a removes the old Sidekiq worker and the application's Redis dependency. Redis infrastructure was removed by PR 4b on 2026-12-16, after about a week of soak and Infrastructure review.

## PR 4a merge gates

The PR must remain draft and must not be marked ready or merged until all four gates have recorded evidence:

1. #3636 is deployed to production and about a day of monitoring is clean.
2. From the PR 3 production image, `bundle exec rake sidekiq_drain:status` reports empty queues, retry set, scheduled set and workers.
3. All seven old Sidekiq Cron entries are gone and every recurring job has run once on Solid Queue.
4. Infrastructure has disabled any alert on the Sidekiq worker.

PR 4a deletes the drain and cron-removal tasks. Capture their evidence from PR 3 before deploying PR 4a; they are not available in the new image.

The `cache` field in `/healthcheck.txt` and `/healthcheck` keeps its boolean shape but now checks a short-lived read/write in Solid Cache, not a Redis ping. Infrastructure should confirm monitor expectations. The Solid Queue supervisor exposes the existing Prometheus exporter (default port 9394, configurable with `PROMETHEUS_EXPORTER_PORT`); the retired Sidekiq metrics are not recreated.

## What runs where

| Worker (one process each) | Queues | Threads |
|---|---|---|
| default | `default` | 3 |
| analytics | `analytics` | 2 |
| low priority | `low_priority` | 1 |

Recurring tasks (`config/recurring.yml`, all UTC): entity table checks 00:30, school sync 07:30, tomorrow reminders 09:30, next-week reminders 09:35, add-availability reminders 09:40, closed-schools summary Monday 09:00, finished-job clearing hourly at minute 12.

## Historical PR 3 pre-checks

The following PR 3 cutover steps are retained as history, not commands to run on the PR 4a image. Their completion must be evidenced by the merge gates above.

1. **Technical Infrastructure has disabled or replaced the `sidekiq_heart_beat` alert.** The metric no longer exists; the alert would fire.
2. **Deploy window:** not between 09:25 and 09:45 UTC, and not within an hour of 00:30 UTC or Monday 09:00 UTC. The reminder jobs are not idempotent: if the old Sidekiq Cron and the new Solid Queue scheduler both fire, candidates receive duplicate emails and SMS.
3. If the window cannot be avoided, switch the `:reminders` feature flag off before deploying and restore it after the cleanup below. It guards all reminder jobs.
4. Infrastructure has reviewed the Terraform plan and re-confirmed database headroom (see Capacity).
5. The Sidekiq worker is **not** scaled down.

## Capacity

Pool size is 6 per Solid Queue process (`DATABASE_CONNECTION_POOL_SIZE=6`). Each replica runs six processes (supervisor, three workers, dispatcher, scheduler), so the configured ceiling is 36 connections per replica. Production and staging run two replicas (72); development and review run one (36). These are maximum configured pools, not measured usage. Web pools are unchanged (5 per process); the old Sidekiq worker is removed by PR 4a. On 2026-12-09 production peaked at 31 of 856 connections with CPU at 3.5-5%. Infrastructure must re-confirm headroom against the Terraform plan.

Memory per Solid Queue replica was raised (production 3Gi, others 2Gi) because six Rails processes now run in each container. Treat these as starting points and adjust from observed usage. Raise thread counts and the pool size together (pool >= threads + 2).

## Historical PR 3 deploy order

1. Deploy the application image. Terraform makes the Solid Queue worker depend on the web application so startup migrations run first.
2. Wait until the rollout is complete and every old-image Sidekiq pod has terminated. Old pods load the previous `config/schedule.yml` and can re-register Redis entries on startup, so do not clean up while an old pod can restart.
3. From a production application container, remove every old Sidekiq Cron entry. It is idempotent, names each entry and whether it existed, and exits non-zero if any remain:

   ```sh
   bundle exec rake sidekiq_cutover:remove_sidekiq_cron_jobs
   ```

4. If the `:reminders` flag was turned off, turn it back on now.
5. Confirm the Solid Queue scheduler holds each recurring task:

   ```sh
   bundle exec rails runner 'puts SolidQueue::RecurringTask.pluck(:key)'
   ```

## PR 3 first-run evidence

Confirm each of these enqueues once on Solid Queue and completes (Sentry quiet, `SolidQueue::Job` finished): 00:30 entity table checks, 07:30 school sync, 09:30 / 09:35 / 09:40 reminders (check candidates received exactly one message), Monday 09:00 closed-schools summary.

## Historical PR 3 Sidekiq drain

Keep the Sidekiq worker running until this exits zero (queues `default` and `analytics`, retry set, scheduled set and busy workers all empty). Notify retries can take about 11 hours to clear:

```sh
bundle exec rake sidekiq_drain:status
```

This command exists only in PR 3. Record its successful output before marking PR 4a ready.

## Failed jobs

Sidekiq's outer retry (25 attempts over 21 days) is gone. Active Job `retry_on` is unchanged (`Notify::BaseJob`: 7 attempts; `ApplicationJob`: 3). A job that exhausts its retries is reported to Sentry once and stays in `SolidQueue::FailedExecution`. Mission Control is not available in production, so use a production console:

```ruby
SolidQueue::FailedExecution.count
SolidQueue::FailedExecution.includes(:job).limit(20).map { |f| [f.id, f.job.class_name, f.error["message"]] }
SolidQueue::FailedExecution.find(ID).retry                                  # retry one
SolidQueue::FailedExecution.retry_all(SolidQueue::Job.joins(:failed_execution)) # retry all
```

`/healthchecks/solidqueue.txt` reports `failed_executions` for monitoring; it does not change the HTTP status. A failing Worker, Dispatcher or Scheduler still returns 503. The worker exec probe is `pgrep -f solid-queue-worker`; it is not wired to web readiness, so a queue failure does not remove web traffic.

## Monitor for 24 hours

Database connections, CPU, memory and IOPS; Solid Queue table sizes and write volume (analytics events now create job rows in the same database; the hourly clean-up keeps finished jobs for one day); queue latency per queue; `failed_executions`; Sentry volume. If analytics rows grow quickly, shorten retention in a follow-up.

## Rollback

For PR 4a rollback, revert PR 4a and redeploy the PR 3 code and worker Terraform module. Redis was removed by PR 4b, so this also requires recreating Redis by reverting PR 4b first. This restores the removed dependencies and drain tooling, but keeps Solid Queue as the adapter and scheduler. It cannot restore jobs already drained or discarded from Sidekiq.

Keep the Solid Queue and Solid Cache tables. Do not switch adapters or restore old cron entries as part of a PR 4a rollback. Returning to the pre-PR 3 adapter requires a separate coordinated rollback that stops the Solid Queue scheduler before restoring the old schedules and handles already-persisted Solid Queue work explicitly.

PR 4b removes the Redis Terraform module and the `REDIS_URL` secret (2026-12-16), after about a week of soak and Infrastructure review. Reverting PR 4b and applying recreates an empty Redis; its previous contents are lost.
