---
title: "ADR 0001: Replace Redis with Solid Queue and Solid Cache"
nav_order: 30
layout: page
---

# ADR 0001: Replace Redis and Sidekiq with Solid Queue and Solid Cache

- **Status:** Accepted and implemented. The migration was completed on 2026-12-17 and Redis has been destroyed in all environments. This is now a historical record; the sections below keep their original wording where they describe the plan.
- **Decision date and amendments:** amendments 1 to 6 record how the plan changed during delivery.
- **Scope:** Background jobs, cache data, candidate registration data, login sessions

## Context

Before the migration, Redis did these jobs for the service:

- **Background jobs:** Sidekiq runs jobs, scheduled jobs, retries and cron tasks (`config/schedule.yml`). Sidekiq Web is exposed in lower environments only.
- **Cache:** `config.cache_store` uses `:redis_cache_store`.
- **Login sessions:** `config.session_store :cache_store` keeps Rails sessions in the cache, with a 3 hour TTL in production.
- **Unfinished candidate registrations:** these are not in the Rails session. `Candidates::Registrations::RegistrationStore` writes them directly to Redis (the `REDIS` connection pool), under a random UUID key, and they expire after one day.
- **External API responses:** production uses a Redis cache store with the `GIT-API-HTTP` namespace.
- **Rate limiting:** Rack::Attack has no store configured, so its throttle counters and Fail2Ban bans use `Rails.cache` (Redis at the time). It fails open on transient Redis errors.
- **Monitoring:** `Cron::HeartBeatJob` runs every minute and feeds the `sidekiq_heart_beat` metric.

We want fewer moving parts. The primary Postgres/PostGIS database is already operated and backed up.

## Decision

1. Replace Sidekiq with **Solid Queue** and the Redis cache with **Solid Cache**, on the existing primary database. We will not add separate queue or cache databases.
2. Store **unfinished candidate registration data** in its own table, and **login sessions** in a different table. The two tables are not combined.
   - Model each record and its lifecycle on the Rails authentication generator's server-side session record, with a signed cookie that only references the record.
   - Adapt it to the existing identity providers, anonymous registrations, UUID/confirmation links and background-job contracts. We will not replace the authentication providers or generate a new login system.
   - Keep the registration one-day expiry and deletion on completion. Keep existing session lifetimes. The generator's permanent-cookie default must not extend expiry.
   - The login record does not replace every use of the Rails session hash. Compatibility must be checked before runtime work.
3. Keep production **external API responses** in Solid Cache, with the same expiry and `GIT-API-HTTP` namespace.
4. **Retries:** keep or add retries with timing as close as practical to today's effective behaviour. Sentry must be told after the last retry fails. We do not prescribe a blanket ten attempts over four hours.
   - Current source: `ApplicationJob` allows up to three attempts (`attempts: 3`, so two retries) for `StandardError` with `polynomially_longer` waits. `Notify::BaseJob` allows up to seven attempts for its retryable error, waiting 1 minute, 10 minutes, 1 hour, 2 hours, then 4 hours between attempts. `attempts` counts total attempts, not retries. Sidekiq's own retries are separate and add to this.
   - The full effective schedule and the direct Sentry capture paths are still to be mapped.
5. **Mission Control** (jobs dashboard) is available in lower environments only, like Sidekiq Web did. It is not mounted in production. Keep current development access and basic authentication elsewhere. Production operations use a console and a runbook.
6. **Worker health:** follow the Publish approach of checking recent `SolidQueue::Process` heartbeats for the Worker, Dispatcher and Scheduler (when recurring tasks are enabled), instead of an every-minute heartbeat job. Retire `Cron::HeartBeatJob` and the `sidekiq_heart_beat` metric. Remove the old alert together with Technical Infrastructure. Probe wiring is decided with them; a worker failure must not automatically remove web traffic. References: Publish [healthchecks](https://github.com/DFE-Digital/publish-teacher-training/blob/cd9d6796cfc9e8ae7fe717578ef6bd08480adacc/guides/healthchecks.md) and [recurring cutover](https://github.com/DFE-Digital/publish-teacher-training/blob/cd9d6796cfc9e8ae7fe717578ef6bd08480adacc/guides/solid-queue-recurring-cutover.md).
7. **No database scaling now.** Before runtime work, check database capacity and the effective connection pool per process with Technical Infrastructure, including Sidekiq and Solid Queue running together. A capacity problem is escalated, not fixed by assuming a scale-up.

We will not add a cache dashboard, and we will not make UNLOGGED tables mandatory.

## Rationale and consequences

- One less service to run, patch and monitor; the database is already backed up.
- Database load, connections and table size grow. Queue and cache traffic compete with application queries until capacity is checked.
- Jobs, sessions and cache entries move into backups and exports, so privacy matters: protect personal data in job arguments, logs, dashboards and exports, and redact job arguments in logs.
- Expiry must be enforced by the application on read, and expired registrations, sessions and cache entries must be deleted periodically.
- Rack::Attack will use Solid Cache through `Rails.cache`, with no separate store. Before runtime work, verify counter increments, expiry and Fail2Ban ban behaviour on Solid Cache, and keep the fail-open error handling. That handling currently rescues Redis error classes (`TRANSIENT_REDIS_ERRORS`) and needs adapting to database errors. If a needed feature is unsupported, report it rather than changing the architecture.

## Alternatives rejected

- Keep Redis and Sidekiq: keeps the extra service and its network reliability issues.
- Separate queue and cache databases: extra infrastructure; not needed now.
- Scale up the database now: not justified before measurement.
- Combine registrations and login sessions in one table: different lifecycles and privacy needs.
- Replace the authentication providers or build a new login system: out of scope.
- Copy the older blanket ten attempts / four-hour retry policy: does not match current effective behaviour.
- Mount Mission Control in production: it would be a new production exposure.

## Rollout

Each step is a separate change.

1. **This ADR and prechecks:** retry schedule, Sentry paths, session-hash compatibility, database capacity and pools, alert and probe wiring.
2. **Candidate registration table**, then **login session table**, separately. Preserve in-flight sessions and registrations during each switch.
3. **Solid Cache first**, including the external API cache.
4. **Solid Queue alongside Sidekiq**, first piloting `Candidates::Registrations::SendEmailConfirmationJob` and `Cron::SyncSchoolsJob`. Sidekiq remains the global adapter; every other job and recurring schedule stays on Sidekiq. Each schedule has one owner at a time, so recurring jobs never run twice.
5. **Global adapter and remaining recurring cutover**, after the pilot is monitored and approved.
6. **Remove Redis and Sidekiq** only after the old queues, scheduled sets and retry sets have drained.

Rollback had limits: reverting code would not have moved new database records or jobs back to Redis. Each step was planned with that in mind.

## Open checks (all completed during delivery)

- Effective retry schedule including Sidekiq retries, and direct Sentry capture paths.
- Rails session-hash uses that the login session table does not cover.
- Database capacity and per-process connection pools.
- Alert removal and probe wiring with Technical Infrastructure.
- Rack::Attack counter, expiry, ban and error-handling compatibility on Solid Cache.

## Related work

AQTS followed the same path: ADR #3313, cache #3312, queue coexistence #3316/#3329, adapter switch #3326, removal #3348. Apply lessons: production dispatcher #12106, reverted bulk cutover #12113, log redaction #12134, Redis removal #12168. These references have not been re-verified for this ADR.

## Amendment 1: sessions and registrations use Solid Cache, not custom tables

- **Status:** Accepted and implemented. This amends decision 2 and rollout step 2. It does not rewrite the original decision.

The Get Into Teaching app moved its sessions to Solid Cache ([get-into-teaching-app#5301](https://github.com/DFE-Digital/get-into-teaching-app/pull/5301)). That is simpler than the custom tables decision 2 described, so we follow it instead.

1. **Sessions** use Rails' built-in `:cache_store` session store, backed by a dedicated Solid Cache instance (`session` namespace) in the primary database. The cookie name, `same_site` setting and lifetimes (three hours in production and staging; one hour in development and test) are unchanged.
2. **Unfinished registrations** stay behind `RegistrationStore` (same interface, UUID keys, JSON values, one-day expiry, deletion on completion), now in a second Solid Cache instance (`registrations` namespace).
3. There are no `browser_sessions` or `candidate_registrations` tables, no custom serializer, no phased cutover and no login/registration state tables. The two instances share the one `solid_cache_entries` table. Rails.cache, the external API cache and Rack::Attack initially stayed on Redis; see amendment 2 for their move to Solid Cache. Sidekiq and its Redis connection remain on Redis.

**Decisions recorded** (selected by the user for the planned cutover; they are not approval to deploy now):

- Accept a planned session reset and loss of unfinished registrations at cutover.
- Use standard Rails serialization, matching GiT.

**Consequences and risks**

- Everyone is signed out once, and registrations that are not finished at cutover are lost. See [the cutover runbook](session-storage-cutover.md) for the preflight and for what happens to old confirmation links and pending jobs.
- Rollback was not lossless. Reverting code would have returned to Redis (now removed); sessions and registrations created in the database are lost.
- Solid Cache deletes rows by age, size or entry count when those limits are configured, never by an entry's own expiry; expired entries are just not returned. `max_age` is 2 days (more than the longest TTL) and counts from the row's first write, not the last. A registration or session rewritten for more than two days is evicted, which is narrower than Redis' reset-on-write. Characterised with solid_cache 1.0.10 in `spec/solid_cache/store_spec.rb`: an entry rewritten at 47 hours is removed at 49 hours despite a live `expires_in`. Only a session or registration continuously active for over two days is affected, but this is routine eviction of live data, not covered by the accepted cutover reset. **Decision recorded (user, separate from the cutover reset):** keep `max_age` at two days and accept possible loss of still-active sessions or registrations. Raising it would only postpone the loss. No custom lifecycle mechanism is added. `max_size` and `max_entries` are unset on purpose, so live entries are not evicted by those limits.
- Namespaces only separate keys. Both uses share one table, one age policy, and any Solid Cache clear. The API client clears its whole cache on POST/PUT to `/api/teaching_events`; amendment 2 records the guard that allows its cache to share the table safely.
- The table holds personal data (registrations contain candidate details; sessions contain identity data). It is blocked from analytics in `config/analytics_blocklist.yml`, appears in database backups and must stay out of logs and sanitised or shared dumps.
- Storage errors are raised, not swallowed, so a failed write is never treated as a saved session or registration.
- **Database capacity is still UNVERIFIED.** Technical Infrastructure must confirm the primary database and connection pools can hold about two days of entries before rollout.

## Amendment 2: remaining cache stores use Solid Cache

- **Status:** Accepted and implemented.
- **Scope:** `Rails.cache`, the Get Into Teaching API client's HTTP cache and Rack::Attack counters/bans in production and staging. Sidekiq, its Redis connection pool and `Cron::HeartBeatJob` remain on Redis and are out of scope.

1. `Rails.cache` and the API client's HTTP cache use separate namespaces in the existing `solid_cache_entries` table. Rack::Attack uses `Rails.cache`. No cache data is migrated.
2. Keep the table's existing two-day `max_age` and unset `max_size`/`max_entries`; all namespaces share that physical eviction policy. `max_age` is an age threshold for cleanup, not a hard size cap: Solid Cache 1.0.10 schedules cleanup from writes, with defaults `expiry_method: :thread`, `expiry_batch_size: 100`, and an expected two cleanup batches per 100 writes. Old rows can remain longer than two days when a cleanup pass is delayed or no writes occur. API response TTLs and Rack::Attack windows/bans are enforced when entries are read; physical row cleanup is separate. As already accepted in amendment 1, an active session or registration rewritten for longer than two days can also be evicted.
3. Solid Cache `clear` truncates/deletes the entire table regardless of namespace. The API client's invalidator calls `store.clear` on POST/PUT when `"#{base_path}/api/teaching_events".start_with?(request_path)`; because the prefix check is reversed, a request to `/` or `/api` would also match. The spec checks every generated operation in each API class referenced by GSE; none matches this condition. Keep that guard current with API call sites. If a future operation matches, do not move it to this table until invalidation is key-specific or the API cache has its own table.
4. Transient errors from the shared `Rails.cache` and API cache are reported to Sentry and return Solid Cache's fallback value, so optional caching does not fail requests. Rack::Attack consequently fails open rather than blocking or returning a 500. The dedicated session and registration stores still raise on storage errors so failed persistence is not reported as success. Its one-minute throttle windows and short bans are tested against the real Solid Cache store. The deployment's `FAIL2BAN` duration must not exceed the shared two-day `max_age` (2,880 minutes), or a ban could be physically evicted before its configured expiry; verify the deployed value before rollout.

5. The client uses `faraday-http-cache` 3.0.0's default `ByUrl` strategy. GSE currently calls five GET route templates: `GET /api/lookup_items/teaching_subjects`, `GET /api/privacy_policies/latest`, `GET /api/operations/health_check`, `GET /api/schools_experience/candidates/{id}`, and `GET /api/schools_experience/candidates?ids=...`. The first three have static URLs; the last two vary by candidate IDs/query values. ByUrl stores one Solid Cache key per distinct URL and keeps `Vary` response variants inside that key's serialized value. No `max_entries` is configured, so dynamic URLs and any response variants make the number of keys/serialized bytes unbounded by the route count.
6. Faraday caches only its allowed HTTP status codes when the response is fresh or has an ETag/Last-Modified validator, unless `no-store` forbids it. It uses `Cache-Control: s-maxage`/`max-age` or `Expires` (adjusted for `Age`) to decide freshness; validators allow stale entries to be revalidated. It does **not** pass those TTLs as `expires_in` to the Solid Cache store: its strategy writes response values without store options. A stale response is not served fresh, but its row remains until overwritten or Solid Cache's write-triggered cleanup removes it.
7. An unauthenticated production probe on 2026-12-03 observed `/api/operations/health_check` returning 200 with a 142-byte body and no `Cache-Control`, `Expires`, `Vary`, `ETag` or `Last-Modified`; Faraday therefore does not store that response. The same probe got 401/empty bodies for the lookup and privacy-policy endpoints. The local environment has no `GIT_API_TOKEN`, so successful authenticated response headers and typical protected-response sizes could not be measured. Do not treat the health-check size or 401 responses as representative cache entries.

**Cutover effects and capacity:** Redis cache contents are not copied and stop being read after cutover. Rack::Attack counters and active bans start empty once. Its two per-IP throttle rules create one counter key per IP per one-minute bucket, expiring just after the bucket; Fail2Ban creates a short-lived count key per hostile IP and a ban key per banned IP for `FAIL2BAN` minutes. Solid Cache respects these TTLs on reads, but old counter/ban rows need a later cleanup pass. The API HTTP cache starts cold, so monitor Get Into Teaching API traffic and latency during warm-up.

There is no finite worst-case row/byte count in the current configuration: three GET URLs are static, but distinct candidate IDs and `ids` lists create new URL keys, and no response-variant cap, Solid Cache `max_entries`, or `max_size` is configured. A useful capacity estimate is `static cacheable URLs + distinct candidate GET URLs in 48 hours`, multiplied by measured serialized response size, plus per-IP throttle/ban rows and session/registration data. Successful protected response sizes and 48-hour URL/IP volumes are not available in this repository; Technical Infrastructure must measure representative traffic/payload sizes and confirm database/pool headroom before rollout. Keep `max_size` unset in this PR because it applies to the shared table and could evict live sessions or registrations. The current two-day age policy is not a hard growth guarantee; if a hard limit is required, it needs an explicit decision about table-level eviction or isolating the API cache.

Rollback would have returned `Rails.cache` and the API client to their previous Redis stores (no longer possible, as Redis is destroyed); no Solid Cache values are copied back. Redis values from before cutover may remain until their own expiry and should be assessed if stale data matters. Sessions and registrations remain in Solid Cache as established by amendment 1. Leave `solid_cache_entries` in place.

## Amendment 3: Solid Queue pilot alongside Sidekiq

- **Status:** Superseded by amendment 4 for job routing; accepted for the pilot implementation; implemented and later superseded.
- **Scope:** One Active Job and one recurring job only. This is a real two-job pilot, not a canary.

1. Keep Sidekiq as the global Active Job adapter. Only `Candidates::Registrations::SendEmailConfirmationJob` opts into Solid Queue on `default`, and only `Cron::SyncSchoolsJob` moves to Solid Queue recurring on `low_priority` at the existing `07:30 UTC` run time. `Notify::EmailJob` and all other jobs and schedules remain on Sidekiq.
2. Run the Solid Queue worker against the existing primary database. Use `probe_command = ["pgrep", "-f", "solid-queue-worker"]` for Kubernetes startup and liveness probes, matching [Apply and Manage](https://github.com/DFE-Digital/apply-for-teacher-training/blob/main/terraform/aks/application.tf). Solid Queue 1.7.2 sets that worker process title in the default fork mode. Repeated probe failures restart the container when no worker process is present; the probe does not check database access or job progress. The dedicated `/healthchecks/solidqueue.txt` endpoint remains the deeper dependency check, reporting recent `SolidQueue::Process` heartbeats for the Worker, Dispatcher and Scheduler. It is not wired to the exec probe or the web `/check` readiness endpoint, so a queue failure does not remove web traffic. Mission Control is available only outside production, under the same basic authentication as Sidekiq Web, and displays only Solid Queue jobs. The confirmation job's registration UUID and host are redacted from its logs and Mission Control views. Keep `Cron::HeartBeatJob` and `sidekiq_heart_beat` until PR 3.
3. Before production rollout, Technical Infrastructure must confirm database capacity and connection headroom for the web, Sidekiq and Solid Queue workloads. No database scale-up is included.
4. For rollback, stop the Solid Queue worker and its scheduler, restore Sidekiq routing and scheduling, then drain or manually re-enqueue the already-persisted Solid Queue jobs. Do not remove the Solid Queue tables until queued and in-progress work is handled; reverting application code does not move jobs between databases or queues.

## Amendment 4: all jobs, cron and analytics move to Solid Queue

- **Status:** Accepted and implemented. Supersedes the "Sidekiq stays the global adapter" part of amendment 3. Removing the Sidekiq and Redis dependencies followed in amendments 5 and 6.
- **Scope:** Every Active Job, every scheduled job, the DfE Analytics queue and heartbeat retirement, in one change.

1. **Adapter:** `config.active_job.queue_adapter = :solid_queue` in production (inherited by staging). The two per-class opt-ins are removed. Sidekiq receives no new work.
2. **Queues:** `default` (3 threads), `analytics` (2 threads) and `low_priority` (1 thread), each its own worker process, with `default` listed first. A spec fails if any job's queue, or the DfE Analytics queue, is not served by `config/queue.yml`. Per-process pool size is 6 (threads plus headroom).
3. **Cron:** all schedules are in `config/recurring.yml`, in UTC to keep the Sidekiq Cron instants: closed schools Monday 09:00, tomorrow/next-week/add-availability reminders 09:30/09:35/09:40, entity table checks 00:30, school sync 07:30. `config/schedule.yml` is deleted. Old Redis entries are removed by `sidekiq_cutover:remove_sidekiq_cron_jobs`.
4. **Failures:** `retry_on` is unchanged (`Notify::BaseJob`: seven attempts). Sidekiq's outer 25-attempt retry no longer exists; final failures stay in `SolidQueue::FailedExecution`, are reported to Sentry once, and are found and retried from a console (Mission Control is not available in production). `/healthchecks/solidqueue.txt` reports `failed_executions` for information only.
5. **Heartbeat retired:** `Cron::HeartBeatJob` and the `sidekiq_heart_beat` metric are removed. Worker liveness is the `pgrep` probe and `SolidQueue::Process` heartbeats. Infra must disable the old alert before deploy.
6. **Drain:** the Sidekiq worker keeps running until `sidekiq_drain:status` reports empty queues, retry set, scheduled set and workers.
7. **Capacity:** unchanged decision of no database scale-up (peak 31 of 856 connections on 2026-12-09). Production and staging now run two Solid Queue replicas.

## Amendment 5: remove Sidekiq and Redis application wiring (PR 4a)

- **Status:** Accepted and implemented (PR 4a), after its merge gates were evidenced. This supersedes the temporary Sidekiq drain deployment in amendment 4.
- **Scope:** Remove Sidekiq gems, configuration, dashboard, drain tooling, local services and the old worker Terraform module in the same deployment. The Redis service and `REDIS_URL` secret were left for PR 4b.

Production sessions, registrations, Rails cache, API cache and rate limiting remain on Solid Cache. Development and test use an in-memory Rails cache and cache-backed sessions; dedicated registration storage remains on Solid Cache. The healthcheck's existing boolean `cache` field now probes Solid Cache with a short-lived read/write. Rack::Attack continues to fail open and report database, system, I/O and timeout errors to Sentry.

The Solid Queue supervisor starts the existing Prometheus exporter; Mission Control remains non-production only. `connection_pool` is no longer directly pinned for Sidekiq and remains an Active Support dependency. The API client's circuit-breaker dependency chain still includes the `redis` gem via Stoplight and Redlock, but Stoplight's default store is memory and no application configuration selects its Redis store; this is not a Redis service consumer.

The deleted cron-removal and drain tasks were run, and their output captured from the PR 3 image, before PR 4a was marked ready. At the time, reverting PR 4a and redeploying would have restored the dependencies and old worker (after Redis was recreated by reverting PR 4b), but would not have restored drained Sidekiq work or moved Solid Queue jobs back to Redis.

## Amendment 6: remove the Redis service (PR 4b)

- **Status:** Accepted and implemented (PR 4b), merged and deployed. Redis was destroyed in all environments after about a week of PR 4a soak, Infrastructure confirming no other consumer, and a per-environment plan showing only the Redis destroy. The migration was completed on 2026-12-17.
- **Scope:** Remove the `redis-cache` Terraform module and the `REDIS_URL` secret. Redis is removed in development, review, staging and production, applied in that order. Postgres, Solid Queue and Solid Cache Terraform are unchanged. No data is migrated; Redis contents are discarded.
- **Rollback (historical):** none is planned now that the migration is complete. Redis contents are gone, so any return to Redis would start empty and would need new work.
