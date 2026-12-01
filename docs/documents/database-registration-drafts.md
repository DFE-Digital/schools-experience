---
title: Database-backed registration drafts
layout: page
---

# Database-backed registration drafts

Candidate registration answers are stored in `candidates_registration_drafts`, not in Redis or Solid Cache.
`Candidates::RegistrationDraft` owns persistence, status and expiry; the existing registration-session classes still reconstruct the wizard forms and apply GiTiS-prefill rules.
There is no new authentication system or generic browser-session table.

## Browser references and retention

Each school has an independent signed, HttpOnly, SameSite=Lax cookie containing a draft reference, not answers.
References are bound to a generation in the Rails session, so candidate identity changes and loss of that session cannot expose old drafts.
References use the configured session duration, not a permanent-cookie lifetime.
Active reads renew the browser reference without extending the draft's data expiry.
Signing out alone keeps references; signing in as a different candidate invalidates them, including after sign-out.
The Rails session hash itself remains cache-backed; migrating login sessions is separate work.

Successful step/status saves renew a draft's one-day expiry.
Reads, confirmation resends and notification-job attempts do not extend it.
Expired rows are immediately unavailable even if physical deletion has not run.
Completed rows remain until the placement-request job has enqueued both notifications, then are deleted.
The hourly cleanup job deletes expired rows in batches and logs counts and expiry age, not answers.
Queue failures must be investigated through the existing job/error monitoring.

Drafts contain personal information, including background-check answers.
They must not be added to the analytics export allowlist or routine diagnostic output.
Before production activation, confirm backup/export retention and access controls cover this table.
Deleting a row does not remove copies already held in backups.
Obtain privacy approval if the existing controls do not cover this data.

## Out-of-hours hard switch

This release does not migrate existing Redis registrations.
Candidates with unfinished applications must restart; old confirmation links show the existing expired-session page.
The URL shape and UUID-based job arguments remain unchanged for new registrations.

1. Agree the release window and confirm primary-database capacity and per-process connection pools with Technical Infrastructure.
2. Pause registration traffic and let in-flight requests finish so the old release cannot save more answers or enqueue registration jobs.
3. Keep the old workers running against Redis until `Candidates::Registrations::SendEmailConfirmationJob` and `Candidates::Registrations::PlacementRequestJob` have drained, including their scheduled/retry entries. Resolve failed jobs before proceeding. Do not purge shared queues or discard notifications.
4. Stop the old web/worker release, apply the additive table migration and deploy the new release to web and workers together. Do not serve mixed-version registration traffic.
5. Before reopening, check saving/resuming two different-school drafts, anonymous email confirmation without the originating browser cookie, signed-in submission, notification handoffs, expiry and cleanup scheduling.
6. Confirm an old Redis-only UUID shows the expired-session page, then reopen registration traffic.

The old browser registration map is ignored and removed when encountered.
Old Redis registration keys can expire under their existing TTL; there is no import, fallback, dual writing or migration flag.
Do not flush Redis: Rails sessions, caching, rate limits and jobs still use it.
Rehearse these steps in a lower environment before the production window.

## Rollback

Before reopening traffic, the previous release can use any still-live Redis registrations.
After accepting database-backed registrations, reverting to Redis-only code strands the new drafts and their queued registration jobs.
Pause registrations and resolve those jobs with the matching database-backed release before considering rollback.
An emergency rollback at that point requires explicitly accepting another application-restart boundary; there is no reverse migration.
Prefer a forward fix.

## Follow-up infrastructure work

Carry the hourly cleanup schedule into the later Solid Queue migration with exactly one scheduler owner.
Moving registration answers does not migrate login sessions, replace the cache adapter or remove Redis infrastructure.
