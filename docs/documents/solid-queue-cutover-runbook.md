# Solid Queue runbook

**Status:** the cutover from Sidekiq to Solid Queue is complete (2026-12-17). Sidekiq and Redis are gone from the application and infrastructure, so the old drain, cron-removal and rollback steps have been removed. This page now covers operating Solid Queue.

All Active Jobs, all scheduled jobs and the DfE Analytics queue run on Solid Queue in the primary database.

The `cache` field in `/healthcheck.txt` and `/healthcheck` is a boolean that checks a short-lived read/write in Solid Cache. The Solid Queue supervisor exposes the existing Prometheus exporter (default port 9394, configurable with `PROMETHEUS_EXPORTER_PORT`). The old Sidekiq metrics no longer exist.

## What runs where

| Worker (one process each) | Queues | Threads |
|---|---|---|
| default | `default` | 3 |
| analytics | `analytics` | 2 |
| low priority | `low_priority` | 1 |

Recurring tasks (`config/recurring.yml`, all UTC): entity table checks 00:30, school sync 07:30, tomorrow reminders 09:30, next-week reminders 09:35, add-availability reminders 09:40, closed-schools summary Monday 09:00, finished-job clearing hourly at minute 12.

## Capacity

Pool size is 6 per Solid Queue process (`DATABASE_CONNECTION_POOL_SIZE=6`). Each replica runs six processes (supervisor, three workers, dispatcher, scheduler), so the configured ceiling is 36 connections per replica. Production and staging run two replicas (72); development and review run one (36). These are maximum configured pools, not measured usage. Web pools are unchanged (5 per process). On 2026-12-09 production peaked at 31 of 856 connections with CPU at 3.5-5%. Re-check headroom with Infrastructure before raising threads or replicas.

Memory per Solid Queue replica was raised (production 3Gi, others 2Gi) because six Rails processes now run in each container. Treat these as starting points and adjust from observed usage. Raise thread counts and the pool size together (pool >= threads + 2).

## Failed jobs

There is no outer retry layer. Active Job `retry_on` applies (`Notify::BaseJob`: 7 attempts; `ApplicationJob`: 3). A job that exhausts its retries is reported to Sentry once and stays in `SolidQueue::FailedExecution`. Mission Control is not available in production, so use a production console:

```ruby
SolidQueue::FailedExecution.count
SolidQueue::FailedExecution.includes(:job).limit(20).map { |f| [f.id, f.job.class_name, f.error["message"]] }
SolidQueue::FailedExecution.find(ID).retry                                  # retry one
SolidQueue::FailedExecution.retry_all(SolidQueue::Job.joins(:failed_execution)) # retry all
```

`/healthchecks/solidqueue.txt` reports `failed_executions` for monitoring; it does not change the HTTP status. A failing Worker, Dispatcher or Scheduler still returns 503. The worker exec probe is `pgrep -f solid-queue-worker`; it is not wired to web readiness, so a queue failure does not remove web traffic.

## What to monitor

Database connections, CPU, memory and IOPS; Solid Queue table sizes and write volume (analytics events now create job rows in the same database; the hourly clean-up keeps finished jobs for one day); queue latency per queue; `failed_executions`; Sentry volume. If analytics rows grow quickly, consider shortening retention.
