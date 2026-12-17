---
title: Session and registration storage cutover
nav_order: 31
layout: page
---

# Session and registration storage cutover

Historical record for [ADR 0001, amendments 1 and 2](adr-0001-solid-queue-and-solid-cache.md#amendment-1-sessions-and-registrations-use-solid-cache-not-custom-tables). The migration is complete (2026-12-17) and Redis has been destroyed in all environments. Nothing here is a to-do list. There is no rollback to Redis.

## What moved

Rails sessions and unfinished candidate registrations moved from Redis to Solid Cache in the primary database. Later, `Rails.cache`, the API client's HTTP cache and Rack::Attack counters also moved. Development and test use an in-memory Rails cache and cache-backed sessions; dedicated registration storage still uses Solid Cache.

## What was abandoned

No data was migrated. The user accepted a planned session reset and loss of unfinished registrations at cutover.

- **Sessions:** everyone was signed out once and anonymous form state was lost.
- **Registrations:** a registration started before cutover could not be resumed. The candidate had to start again.
- **Old confirmation links** (`/candidates/confirm/<uuid>`) for pre-cutover registrations show the existing session-expired behaviour.
- **Pending registration jobs** (`Candidates::Registrations::SendEmailConfirmationJob` and `PlacementRequestJob`) raised `SessionNotFound` and went through the normal job retry and Sentry path.
- Redis cache contents were abandoned and have now been destroyed with the Redis service.

## Rails and API cache

Production and staging moved `Rails.cache` and the API client's HTTP cache from Redis to the shared `solid_cache_entries` table. Rack::Attack uses `Rails.cache`. The notes below record the cutover effects and capacity reasoning, and the cache limits still apply.

- Redis cache contents were abandoned, not migrated. `Rails.cache` started cold, and Rack::Attack counters and active bans reset once. The API HTTP cache also started cold.
- Transient Solid Cache errors from `Rails.cache` and the API cache are reported to Sentry and return fallback values, so optional cache failures do not break requests. The dedicated session and registration stores retain their strict error behavior.
- The API invalidator calls `clear` for matching POST/PUT requests. Solid Cache `clear` truncates/deletes the whole table, ignoring namespaces. The current GSE generated operations are guarded by `spec/solid_cache/store_spec.rb`; keep the enumerated operations current. A new matching operation must use key-based invalidation or a separate table before it is moved to Solid Cache.
- GSE currently calls five GET route templates: three static (`lookup_items/teaching_subjects`, `privacy_policies/latest`, `operations/health_check`) and two candidate-specific (`schools_experience/candidates/{id}` and `schools_experience/candidates?ids=...`). The client's default `ByUrl` strategy stores one Solid Cache key per full URL; any `Vary` variants live inside that key's value. Candidate IDs and ID-list query values make the URL count unbounded by the five templates, and no variant cap is configured.
- `faraday-http-cache` 3.0.0 caches only allowed response status codes when a response is fresh or has an ETag/Last-Modified validator, unless `no-store` forbids it. It checks `Cache-Control` (`s-maxage`/`max-age`) or `Expires`, adjusted by `Age`; validators permit revalidation. It does not pass response freshness as `expires_in` to the store. A stale value is revalidated rather than served fresh, but remains in the table until replaced or age cleanup runs.
- Evidence captured 2026-12-03 without credentials: production `GET /api/operations/health_check` returned 200, 142 body bytes and no `Cache-Control`, `Expires`, `Vary`, `ETag` or `Last-Modified`, so Faraday does not store it. `GET /api/lookup_items/teaching_subjects` and `/api/privacy_policies/latest` returned 401 with empty bodies. The local environment has no API token, so successful authenticated response headers and representative protected response sizes are unverified.
- Solid Cache 1.0.10's configured two-day `max_age` is not a hard cap and there is no scheduled purge. It only schedules asynchronous cleanup after writes; defaults are a background thread, 100-row batches and roughly one batch per 50 successful writes. Stale rows can remain longer when cleanup is delayed or there are no writes. `max_size` and Solid Cache `max_entries` are unset. Thus the worst-case table size cannot be calculated from route count: estimate it as static cacheable URLs plus distinct candidate URLs/ID lists in 48 hours times measured serialized response size, plus per-IP rate-limit/ban records and session/registration data. Infrastructure was asked to measure volume and size and confirm DB/pool headroom before rollout.
- Rack::Attack has two per-IP, one-minute counters (one key per IP per bucket and rule, expiring just after the bucket), plus a short-lived per-IP Fail2Ban count and a ban key lasting `FAIL2BAN` minutes. Logical TTLs are enforced on read; physical deletion still waits for Solid Cache cleanup. Verify `FAIL2BAN` is no more than 2,880 minutes, or the shared two-day age cleanup could end a ban early.

**Capacity recommendation (as made at cutover, still in force):** keep the accepted two-day `max_age` and do not set `max_size`: a size cap is shared by sessions and registrations and could evict live data. This leaves no hard upper bound. Infrastructure was to measure 48-hour URL/IP cardinality and representative response sizes, confirm headroom, and set a table-size alert on `solid_cache_entries` row count and `pg_total_relation_size`. If the measured volume needs a hard limit, make a separate explicit decision between a shared-table cap (with session/registration eviction risk) and isolating the API cache. The repository has no data to justify a numeric cap today.

Do not call `clear` or `delete_matched` on any store using `solid_cache_entries`. Namespaces do not isolate either operation. The application has no such caller for the stores in this cutover.

## Data handling

The table contains personal data. It is excluded from analytics (`config/analytics_blocklist.yml`, checked by `rake dfe:analytics:check`), included in backups, and must be left out of logs and sanitised or shared dumps. A Solid Cache clear removes all sessions and registrations.

## Cache clears (verified boundary)

Solid Cache `clear` (installed solid_cache 1.0.10, `SolidCache::Entry.clear_truncate`/`clear_delete`) truncates or deletes the whole `solid_cache_entries` table; the namespace does not scope it, so it would remove every session and registration.

The get_into_teaching_api_client `CacheInvalidator` calls `store.clear` on POST/PUT when `"#{base_path}/api/teaching_events".start_with?(request_path)`. This is a reversed prefix check, so a request to `/` or `/api` would also match. The API cache now shares the Solid Cache table, so this is guarded by a spec that invokes every generated operation in the API classes referenced by GSE. None matches the invalidation path. There is no runtime application call to `clear` or `delete_matched` on `Rails.cache` or the API cache. The test suite's `Rails.cache.clear` setup runs against the test store; the Solid Cache spec's direct `store.clear` is intentional coverage of the table-wide behavior. Rack::Attack's upstream `Cache#reset!` method calls `delete_matched` if invoked, but the application has no callsite; do not use it against this shared store without separately verifying the Solid Cache matcher behavior.

If a future operation matches, do not put that API cache on the shared table until invalidation is key-specific or the API cache has a separate table. A namespace alone is not protection.

## Eviction of long-lived entries

`max_age` counts from an entry's first write. A session or registration kept alive by rewrites is evicted once it is older than two days, even though its own expiry is later (characterised in `spec/solid_cache/store_spec.rb`). The user decided to keep `max_age` at two days and accept possible loss of still-active sessions or registrations. This is accepted ongoing behaviour, separate from the one-off cutover reset.
