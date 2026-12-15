---
title: Session and registration storage cutover
nav_order: 31
layout: page
---

# Session and registration storage cutover

Applies to [ADR 0001, amendments 1 and 2](adr-0001-solid-queue-and-solid-cache.md#amendment-1-sessions-and-registrations-use-solid-cache-not-custom-tables). Nothing here is approval to deploy; capacity confirmation from Technical Infrastructure is still outstanding.

## What changes

Rails sessions and unfinished candidate registrations move from Redis to Solid Cache in the primary database. There is no data migration. The user accepted a planned session reset and loss of unfinished registrations at cutover.

- **Sessions:** everyone is signed out once and anonymous form state is lost.
- **Registrations:** a registration started before cutover cannot be resumed. The candidate must start again.
- **Old confirmation links** (`/candidates/confirm/<uuid>`) for pre-cutover registrations show the existing session-expired behaviour.
- **Pending registration jobs** (`Candidates::Registrations::SendEmailConfirmationJob` and `PlacementRequestJob`) call `RegistrationStore#retrieve!`. After cutover they raise `SessionNotFound` and go through the normal job retry and Sentry path; they do not send email.
- Old session and registration Redis keys expire on their own TTL (one day for registrations, three hours for sessions). Nothing deletes them. Rails and API cache values are also not migrated or explicitly cleared; see the cache cutover below.

## Preflight

1. Capacity: confirm the database and pools with Technical Infrastructure. **Outstanding.**
2. Drain: in Sidekiq (queues, scheduled and retry sets), check for `SendEmailConfirmationJob` and `PlacementRequestJob`. Wait for them to finish, or accept that they will fail and be retried to exhaustion.
3. Choose a quiet time and tell support that candidates mid-registration will need to restart.
4. Run the `solid_cache_entries` migration before the new code is deployed.

## Deploy

Deploy the code. No flags or phases. Check sign-in for candidates and schools, a new registration through to email confirmation, and logout.

## Rails and API cache cutover

In production and staging, `Rails.cache` and the API client's HTTP cache move from Redis to the shared `solid_cache_entries` table. Rack::Attack uses `Rails.cache`; Sidekiq and its Redis pool remain on Redis. Development and test store settings are unchanged.

- Redis cache contents are abandoned, not migrated. `Rails.cache` starts cold, and Rack::Attack counters and active bans reset once. The API HTTP cache also starts cold; monitor Get Into Teaching API request volume and response times while it warms up.
- Transient Solid Cache errors from `Rails.cache` and the API cache are reported to Sentry and return fallback values, so optional cache failures do not break requests. The dedicated session and registration stores retain their strict error behavior.
- The API invalidator calls `clear` for matching POST/PUT requests. Solid Cache `clear` truncates/deletes the whole table, ignoring namespaces. The current GSE generated operations are guarded by `spec/solid_cache/store_spec.rb`; keep the enumerated operations current. A new matching operation must use key-based invalidation or a separate table before it is moved to Solid Cache.
- GSE currently calls five GET route templates: three static (`lookup_items/teaching_subjects`, `privacy_policies/latest`, `operations/health_check`) and two candidate-specific (`schools_experience/candidates/{id}` and `schools_experience/candidates?ids=...`). The client's default `ByUrl` strategy stores one Solid Cache key per full URL; any `Vary` variants live inside that key's value. Candidate IDs and ID-list query values make the URL count unbounded by the five templates, and no variant cap is configured.
- `faraday-http-cache` 3.0.0 caches only allowed response status codes when a response is fresh or has an ETag/Last-Modified validator, unless `no-store` forbids it. It checks `Cache-Control` (`s-maxage`/`max-age`) or `Expires`, adjusted by `Age`; validators permit revalidation. It does not pass response freshness as `expires_in` to the store. A stale value is revalidated rather than served fresh, but remains in the table until replaced or age cleanup runs.
- Evidence captured 2026-12-03 without credentials: production `GET /api/operations/health_check` returned 200, 142 body bytes and no `Cache-Control`, `Expires`, `Vary`, `ETag` or `Last-Modified`, so Faraday does not store it. `GET /api/lookup_items/teaching_subjects` and `/api/privacy_policies/latest` returned 401 with empty bodies. The local environment has no API token, so successful authenticated response headers and representative protected response sizes are unverified.
- Solid Cache 1.0.10's configured two-day `max_age` is not a hard cap and there is no scheduled purge. It only schedules asynchronous cleanup after writes; defaults are a background thread, 100-row batches and roughly one batch per 50 successful writes. Stale rows can remain longer when cleanup is delayed or there are no writes. `max_size` and Solid Cache `max_entries` are unset. Thus the worst-case table size cannot be calculated from route count: estimate it as static cacheable URLs plus distinct candidate URLs/ID lists in 48 hours times measured serialized response size, plus per-IP rate-limit/ban records and session/registration data. Infrastructure must get those volume and size measurements and confirm DB/pool headroom before rollout.
- Rack::Attack has two per-IP, one-minute counters (one key per IP per bucket and rule, expiring just after the bucket), plus a short-lived per-IP Fail2Ban count and a ban key lasting `FAIL2BAN` minutes. Logical TTLs are enforced on read; physical deletion still waits for Solid Cache cleanup. Verify `FAIL2BAN` is no more than 2,880 minutes, or the shared two-day age cleanup could end a ban early.

**Capacity recommendation:** retain the accepted two-day `max_age` for this PR and do not set `max_size`: a size cap is shared by sessions and registrations and could evict live data. This leaves no hard upper bound; deployment is gated on Infrastructure measuring 48-hour URL/IP cardinality and representative response sizes, confirming headroom, and setting a table-size alert on `solid_cache_entries` row count and `pg_total_relation_size`. If the measured volume needs a hard limit, make a separate explicit decision between a shared-table cap (with session/registration eviction risk) and isolating the API cache. The repository has no data to justify a numeric cap today.

Do not call `clear` or `delete_matched` on any store using `solid_cache_entries`. Namespaces do not isolate either operation. The application has no such caller for the stores in this cutover.

## Rollback

Reverting code returns `Rails.cache` and the API client to Redis; no Solid Cache values are copied back. Sessions and registrations created in the database are lost. Pre-cutover Redis cache keys may still exist until their own TTLs expire, so do not assume they are gone: assess whether any remaining values could be stale before they are read after rollback. Leave the `solid_cache_entries` table in place.

## Data handling

The table contains personal data. It is excluded from analytics (`config/analytics_blocklist.yml`, checked by `rake dfe:analytics:check`), included in backups, and must be left out of logs and sanitised or shared dumps. A Solid Cache clear removes all sessions and registrations.

## Cache clears (verified boundary)

Solid Cache `clear` (installed solid_cache 1.0.10, `SolidCache::Entry.clear_truncate`/`clear_delete`) truncates or deletes the whole `solid_cache_entries` table; the namespace does not scope it, so it would remove every session and registration.

The get_into_teaching_api_client `CacheInvalidator` calls `store.clear` on POST/PUT when `"#{base_path}/api/teaching_events".start_with?(request_path)`. This is a reversed prefix check, so a request to `/` or `/api` would also match. The API cache now shares the Solid Cache table, so this is guarded by a spec that invokes every generated operation in the API classes referenced by GSE. None matches the invalidation path. There is no runtime application call to `clear` or `delete_matched` on `Rails.cache` or the API cache. The test suite's `Rails.cache.clear` setup runs against the test store; the Solid Cache spec's direct `store.clear` is intentional coverage of the table-wide behavior. Rack::Attack's upstream `Cache#reset!` method calls `delete_matched` if invoked, but the application has no callsite; do not use it against this shared store without separately verifying the Solid Cache matcher behavior.

If a future operation matches, do not put that API cache on the shared table until invalidation is key-specific or the API cache has a separate table. A namespace alone is not protection.

## Eviction of long-lived entries

`max_age` counts from an entry's first write. A session or registration kept alive by rewrites is evicted once it is older than two days, even though its own expiry is later (characterised in `spec/solid_cache/store_spec.rb`). The user decided to keep `max_age` at two days and accept possible loss of still-active sessions or registrations. This is accepted ongoing behaviour, separate from the one-off cutover reset.

## Registration wizard (database-backed registrations)

Unfinished registrations in the new wizard flow live in the `candidate_registrations` table, not Solid Cache (see ADR amendment 4). The flow is chosen by the `registration_wizard` feature flag; the old cache-backed flow is unchanged while the flag is off.

- Cutover: enable the flag per environment. Registrations already in the cache are not migrated and expire after a day.
- Rollback: disable the flag. Drafts in the table are deleted by the expiry job within a day; candidates mid-way through the new flow must start again in the old one.
- Data handling: the table holds personal data, encrypted at rest, listed in `config/analytics_hidden_pii.yml`, and must stay out of logs and shared dumps. Infrastructure must confirm backup retention and provision the Active Record encryption keys before production.
