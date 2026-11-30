---
title: Session and registration storage cutover
nav_order: 31
layout: page
---

# Session and registration storage cutover

Applies to [ADR 0001, amendment 1](adr-0001-solid-queue-and-solid-cache.md#amendment-1-sessions-and-registrations-use-solid-cache-not-custom-tables). Nothing here is approval to deploy; capacity confirmation from Technical Infrastructure is still outstanding.

## What changes

Rails sessions and unfinished candidate registrations move from Redis to Solid Cache in the primary database. There is no data migration. The user accepted a planned session reset and loss of unfinished registrations at cutover.

- **Sessions:** everyone is signed out once and anonymous form state is lost.
- **Registrations:** a registration started before cutover cannot be resumed. The candidate must start again.
- **Old confirmation links** (`/candidates/confirm/<uuid>`) for pre-cutover registrations show the existing session-expired behaviour.
- **Pending registration jobs** (`Candidates::Registrations::SendEmailConfirmationJob` and `PlacementRequestJob`) call `RegistrationStore#retrieve!`. After cutover they raise `SessionNotFound` and go through the normal job retry and Sentry path; they do not send email.
- Old Redis keys expire on their own TTL (one day for registrations, three hours for sessions). Nothing deletes them.

## Preflight

1. Capacity: confirm the database and pools with Technical Infrastructure. **Outstanding.**
2. Drain: in Sidekiq (queues, scheduled and retry sets), check for `SendEmailConfirmationJob` and `PlacementRequestJob`. Wait for them to finish, or accept that they will fail and be retried to exhaustion.
3. Choose a quiet time and tell support that candidates mid-registration will need to restart.
4. Run the `solid_cache_entries` migration before the new code is deployed.

## Deploy

Deploy the code. No flags or phases. Check sign-in for candidates and schools, a new registration through to email confirmation, and logout.

## Rollback

Reverting code returns to Redis. Sessions and registrations created in the database are lost, and Redis entries from before cutover will have expired by then. Leave the `solid_cache_entries` table in place; it is harmless.

## Data handling

The table contains personal data. It is excluded from analytics (`config/analytics_blocklist.yml`, checked by `rake dfe:analytics:check`), included in backups, and must be left out of logs and sanitised or shared dumps. A Solid Cache clear removes all sessions and registrations.

## Cache clears (verified boundary)

Solid Cache `clear` (installed solid_cache 1.0.10, `SolidCache::Entry.clear_truncate`/`clear_delete`) truncates or deletes the whole `solid_cache_entries` table; the namespace does not scope it, so it would remove every session and registration.

The get_into_teaching_api_client `CacheInvalidator` calls `store.clear` on any POST or PUT to `/api/teaching_events`. In this PR that store (`config.x.api_client_cache_store`) is Redis in production and staging, and in-memory elsewhere, and `Rails.cache` stays on Redis. Nothing in the app calls `clear` on the Solid Cache stores, so API invalidation cannot wipe sessions. `spec/solid_cache/store_spec.rb` covers this.

**Prerequisite for the later Solid Cache migration of the API cache or `Rails.cache`:** invalidation must not call a table-wide clear on the shared table (for example, give the API cache its own table or invalidate by key). This is not an accepted logout risk.

## Eviction of long-lived entries

`max_age` counts from an entry's first write. A session or registration kept alive by rewrites is evicted once it is older than two days, even though its own expiry is later (characterised in `spec/solid_cache/store_spec.rb`). The user decided to keep `max_age` at two days and accept possible loss of still-active sessions or registrations. This is accepted ongoing behaviour, separate from the one-off cutover reset.
