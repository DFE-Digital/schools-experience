---
title: DfE Wizard Registration Flow - Plan
type: feat
date: 2026-12-15
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# DfE Wizard Registration Flow - Plan

## Goal Capsule

- **Objective:** A candidate requesting school experience completes the same registration journey as today, and an unfinished registration is never lost to cache eviction or expiry of the browser session store.
- **Means:** Build the registration flow from scratch on the `dfe-wizard` gem, with registration state in a database table, alongside the old flow (KTD1, KTD2).
- **Authority:** The user-visible steps and journey are fixed. Everything else, including the structure of the existing code, is open. Product Contract wins on behaviour; Key Technical Decisions win on mechanism.
- **Stop conditions:** Stop and ask if the gem cannot express the sign-in branch or one-registration-per-school-per-session (KTD3, KTD5), if the Rails encryption keys cannot be provisioned (KTD4), or if Infrastructure rejects the DB table.
- **Execution profile:** Code. Land as several small PRs, units U1-U10 behind a feature flag, then U11 as a separate, later PR after the soak period.
- **Who finishes:** The team implements and ships. Cutover (enabling the flag in production) and removal (U11) are human decisions.

---

## Product Contract

### Summary

Rebuild the candidate registration flow on the DfE Wizard gem as a clean, parallel implementation. Draft registration data lives in a database record instead of the cache. A feature flag chooses which flow candidates enter, so both flows can be compared side by side before the old one and its cache store are removed.

### Problem Frame

Registration state currently lives in a Solid Cache store (`config/initializers/session_store.rb`, `app/services/candidates/registrations/registration_store.rb`) with a one-day TTL. Solid Cache's two-day `max_age` (`config/cache.yml`) can evict live registrations early, which `docs/documents/adr-0001-solid-queue-and-solid-cache.md` already acknowledges. The flow logic is spread across step models, behaviour mixins, a session class, a Gitis subclass and controller concerns (about 1,700 lines), and step order is derived by asking each step whether it is valid. The team wants a simpler, conventional Rails implementation using the gem, with state in the database.

### Requirements

**Journey**
- R1. The candidate sees the same steps, content and order as today: subject and date (fixed-availability schools only; flexible schools start at personal information), personal information, contact information, education, teaching preference, placement preference, availability preference (flexible schools only), background check, application preview, email confirmation, and placement request creation.
- R2. A candidate who has not completed a required step cannot reach a later step by editing the URL; they are sent to the first incomplete step.
- R3. The application preview links to each step for editing, and saving an edit returns to the preview.
- R4. When background check requirements are not met, the candidate sees the existing "unmet requirements" outcome instead of continuing.
- R5. A candidate who matches an existing Gitis contact is offered the sign-in code flow after personal information. After verifying, personal details are filled from Gitis and shown read-only, and the journey continues at contact information. Pre-fill for already signed-in candidates behaves as it does today.
- R6. An unsigned-in candidate confirms their email via a link before the placement request is created, and can request a resend. A signed-in candidate skips confirmation, as does any environment with `skip_candidate_confirmation_emails` enabled.
- R7. Completing the flow creates the placement request, updates Gitis, and sends the school and candidate notifications exactly once, even on a double click or a link revisit.
- R8. An expired or unknown registration shows the existing "session expired" page.
- R9. A candidate can register at different schools in different tabs of one browser; each school has its own registration.

**State and operations**
- R10. Draft registration data lives in a database record with an expiry. A scheduled job deletes expired drafts, and completed registrations leave no personal data behind.
- R11. The new flow is selected by a per-environment feature flag, and both flows are reachable in an environment where the flag is on, for comparison.
- R12. The old flow, its cache store, and its tests are removed after cutover.

**Quality**
- R13. Existing Cucumber and feature specs act as the shared journey definition, and a parity check shows the two flows produce the same placement request and Gitis payload for the same inputs.
- R14. Personal data in the new table is encrypted at rest, excluded from analytics, and kept out of logs.

### Key Decisions

- Both flows run behind a feature flag with no data migration between them. In-flight cached registrations expire at cutover. Governs R10, R11, R12. (session-settled: user-approved, chosen over migrating cached registrations: they are short-lived and a migration adds risk for no benefit)
- Draft state is a new database record per registration with an expiry and cleanup job. Governs R10. (session-settled: user-approved, chosen over keeping the cache for some data: the aim is to remove cache dependence)
- One registration per school per browser session. Governs R9. (session-settled: user-approved)
- Existing Cucumber and feature specs define "the same journey", extended with parity coverage. Governs R13. (session-settled: user-approved)

### Scope Boundaries

- Outside this work: page or content redesign, school-side handling of placement requests, and other uses of the cache or session store.

#### Deferred to Follow-Up Work

- Migrating the school-side onboarding wizard (`app/forms/schools/on_boarding/wizard.rb`) to the gem.
- Moving Rails sessions off Solid Cache.

---

## Planning Contract

### Context and Research

- **Gem:** `dfe-wizard` v1.0.0 (`gem 'dfe-wizard', require: 'dfe/wizard', github: 'DFE-Digital/dfe-wizard', tag: 'v1.0.0'`), Rails 7.1-8.x, Ruby 3.2.4+. Provides step form objects (`DfE::Wizard::Step`), a state store, a branching graph (`StepsProcessor::Graph`), route strategies, `Repository::Model` (assigns the wizard's attributes to an Active Record record and saves), matchers and diagram generators. `Repository::WizardState` stores JSONB keyed by `[key, user_id]`.
- **Existing flow:** step list and journey rules in `app/services/candidates/registrations/registration_state.rb`; storage in `registration_store.rb`; Gitis pre-fill in `gitis_registration_session.rb` and `app/models/bookings/registration_contact_mapper.rb`; completion in `app/controllers/candidates/registrations/placement_requests_controller.rb`, `app/models/bookings/candidate.rb`, `app/models/bookings/placement_request.rb` and `app/jobs/candidates/registrations/placement_request_job.rb`; sign-in in `sign_ins_controller.rb`; entry links in `app/helpers/candidates/school_helper.rb` (the only place outside the flow that links in).
- **Platform:** Rails 8.1, PostgreSQL, Solid Queue recurring jobs in `config/recurring.yml` (already used for `Cron::SyncSchoolsJob`), per-environment flags in `feature-flags.json` read through `Feature.enabled?`, GOV.UK form builder views, `config/analytics.yml` and `config/analytics_hidden_pii.yml` listing analytics columns and PII columns per table, no existing `encrypts` usage.
- **ADR conflict:** `docs/documents/adr-0001-solid-queue-and-solid-cache.md` Amendment 1 deliberately keeps unfinished registrations in Solid Cache and says there are no registration tables. This plan reverses that decision, so U1 adds a new amendment and updates `docs/documents/session-storage-cutover.md`.
- **No local pattern for the gem** (fewer than 3 examples), so the gem's README and `spec/rails-dummy` wizards are the pattern source. No institutional learnings exist (`docs/solutions/` is absent).

### Key Technical Decisions

- KTD1. **Parallel namespace, shared lower layers.** The new flow lives in its own namespace and URLs (`/candidates/schools/:school_id/registration/...`); it shares only `Bookings::*` models, Gitis clients and mailers with the old flow. Nothing in the new flow requires the old code, so U11 is a pure deletion. (session-settled: user-directed — chosen over refactoring the old flow in place: the user wants a ground-up build to compare against)
- KTD2. **A purpose-built `candidate_registrations` table with real columns**, one column per step attribute, plus `token`, `school_id`, `expires_at`, `email_confirmed_at`, `gitis_contact_id`, `completed_at` and `placement_request_id`. The gem's `Repository::Model` reads and writes it. This is chosen over `Repository::WizardState` (untyped JSONB keyed by `user_id`, which candidates lack) because explicit columns give database constraints, simple queries, and an auditable PII list for analytics and encryption.
- KTD3. **The domain lives in one Active Record model, `Candidates::Registration`**, with small concerns (`Expirable`, `Completable`, `GitisPrefill`). Controllers stay thin. The wizard is a skinny coordinator that holds the flow graph; step objects own validation only. Business rules such as "is DBS met" and "is this a fixed school" are methods on the model, read by the graph's predicates.
- KTD4. **Encrypt PII columns with Active Record encryption** (`encrypts`) on every personal-data column: names, email, phone, address, education, teaching preference, background-check answers and free text (objectives, availability). List the PII columns in `config/analytics_hidden_pii.yml` (and the table's other columns in `config/analytics.yml`) so analytics picks them up and stores them appropriately; no spec asserts the encryption or listing. Needs encryption keys in credentials per environment; confirm with Infrastructure in U2 (Open Questions).
- KTD5. **One registration per school per session via the session, not the URL.** An encrypted cookie with a 24-hour expiry (matching the draft lifetime, so it outlives the 3-hour session) stores `{ urn => token }`; a `CurrentRegistration` concern finds the record by token and school and starts a new one if absent. The gem's `state_key` URL parameter is not used, which keeps URLs clean and unguessable tokens out of them.
- KTD6. **Flow graph as the single source of order.** Step order and the skip rules (fixed vs flexible school, sign-in offered, DBS unmet) live only in `Candidates::Registration::Wizard#steps_processor`. R2 is enforced with the gem's `valid_path_to?`, replacing the "first incomplete step" computation.
- KTD7. **Email confirmation uses `generates_token_for :email_confirmation`** with a 24-hour expiry bound to the registration, replacing the `confirm/:uuid` magic link. The new link is `/candidates/schools/:school_id/registration/confirmation/:token`.
- KTD8. **Completion is one model method, `Registration#complete`,** wrapped in `with_lock` and guarded by `completed_at`. It creates the placement request in a transaction, then writes to Gitis and enqueues the notification job. A second call returns the existing placement request, which makes R7 idempotent.
- KTD9. **Feature flag `registration_wizard`** in `feature-flags.json`. `Candidates::SchoolHelper` chooses the entry path. Routes for the new flow are always defined, and the controller returns 404 when the flag is off, so reaching either flow in a flag-on environment works for comparison.
- KTD10. **Cleanup via a Solid Queue recurring job** that deletes registrations where `expires_at` has passed. Completed registrations are deleted by the notification job instead of waiting for expiry. Expiry is 24 hours from last update (`touch` on each step save), matching today's one-day TTL.

### Assumptions

- The step order in `RegistrationState::STEPS` (placement step first, availability preference after placement preference for flexible schools, background check last) is the order the user sees. U4 confirms it against `features/candidates/registrations/wizard.feature` before the graph is written.
- The Gitis API client and its test fakes are unchanged and can be reused (`spec/support/fake_get_into_teaching_api_client.rb`, `spec/support/sign_in_api.rb`).
- The gem's step-attribute-to-model mapping supports flat attributes with the same names as the table's columns. U4 starts with a spike proving `Repository::Model` plus the graph on the first two steps.

### High-Level Technical Design

Flow graph. Dotted edges are branches the graph decides from the registration model.

```mermaid
flowchart TB
  start([School page]) --> fixed{School fixed availability?}
  fixed -->|yes| sd[subject_and_date_information]
  fixed -->|no| pi[personal_information]
  sd --> pi
  pi --> match{Gitis match?}
  match -->|yes, not yet signed in| si[sign_in]
  match -->|no or signed in| ci[contact_information]
  si --> ci
  ci --> ed[education] --> tp[teaching_preference] --> pp[placement_preference]
  pp --> flex{Flexible school?}
  flex -->|yes| ap[availability_preference]
  flex -->|no| bc[background_check]
  ap --> bc
  bc --> dbs{DBS requirements met?}
  dbs -->|no| um[unmet_requirements]
  dbs -->|yes| prev[application_preview]
  prev --> conf{Signed in or confirmation skipped?}
  conf -->|yes| done[complete]
  conf -->|no| mail[confirmation email sent] --> link[email link clicked] --> done
```

Registration lifecycle: `draft` (created on first step save, `expires_at` set) to `awaiting_email_confirmation` (`email_confirmed_at` null after the email is sent) to `completed` (`completed_at` and `placement_request_id` set), then deleted by the notification job. Expired drafts are deleted by the recurring job.

### Output Structure

```text
app/models/candidates/registration.rb
app/models/candidates/registration/
  wizard.rb  state_store.rb  expirable.rb  completable.rb  gitis_prefill.rb  dbs_requirements.rb
  steps/*.rb
app/controllers/candidates/registration/
  steps_controller.rb  previews_controller.rb  confirmations_controller.rb  sign_ins_controller.rb
app/controllers/concerns/candidates/registration/current_registration.rb
app/views/candidates/registration/**
app/jobs/candidates/registration/{send_confirmation_job,notify_job,expire_job}.rb
db/migrate/*_create_candidate_registrations.rb
```

### System-Wide Impact

- **Data:** a new table containing PII (KTD4). Needs the analytics PII listing, encryption keys, backup and retention review with Infrastructure.
- **Jobs:** the placement-request notification job is rewritten to read the database record. The old job keeps working for the old flow until U11.
- **Shared infrastructure:** removes a use of Solid Cache; sessions stay on Solid Cache (deferred).
- **Cutover:** in-flight cached registrations die at cutover (accepted).
- **Observability:** log wizard step saves without values and count completions per flow so the two flows can be compared in production.

### Risks and Dependencies

| Risk | Mitigation |
|---|---|
| Gem is v1.0 and pinned to a GitHub tag | Pin the tag, spike in U4, keep graph and steps thin so an exit costs little |
| Subtle journey differences between flows | Shared Cucumber features plus parity spec (U10) |
| PII in a new table | KTD4, analytics PII listing, expiry job, delete on completion (U9) |
| Double submit creates duplicate placement requests | KTD8 with a concurrency test (U8) |
| Gitis API failures mid-completion | Placement request committed first; Gitis write and notification retried via job as today (U8) |
| Encryption keys not available | Stop condition; Infrastructure confirms in U2 |

### Open Questions

**Deferred to implementation**
- Exact column types, lengths and indexes, taken from the old step validations.
- Whether the education step's JS and no-JS dual degree-subject field survives unchanged; keep the user-visible behaviour, pick the simplest implementation.
- Whether comparison metrics need a dashboard or logs suffice.

---

## Implementation Units

| U-ID | Title | Files (key) | Depends on |
|---|---|---|---|
| U1 | Gem, flag, ADR amendment | `Gemfile`, `feature-flags.json`, `docs/documents/` | none |
| U2 | Registration table and model | `db/migrate`, `app/models/candidates/registration.rb` | U1 |
| U3 | Step form objects | `app/models/candidates/registration/steps/` | U2 |
| U4 | Wizard and flow graph | `app/models/candidates/registration/wizard.rb` | U3 |
| U5 | Routes, controllers, views for steps | `config/routes.rb`, `app/controllers/candidates/registration/` | U4 |
| U6 | Gitis pre-fill and sign-in | `gitis_prefill.rb`, `sign_ins_controller.rb` | U5 |
| U7 | Preview, confirmation email, magic link | `previews_controller.rb`, `confirmations_controller.rb` | U5, U6 |
| U8 | Idempotent completion and notifications | `completable.rb`, `notify_job.rb` | U7 |
| U9 | Expiry, cleanup and PII controls | `expire_job.rb`, `config/recurring.yml`, `config/analytics_hidden_pii.yml` | U2 |
| U10 | Journey and parity tests | `features/`, `spec/features/` | U8, U9 |
| U11 | Cutover and removal of the old flow | `app/**/candidates/registrations/**` | U10, soak period |

### U1. Gem, feature flag and ADR amendment

- **Goal:** Install the gem, add the flag, and record the reversal of ADR Amendment 1.
- **Requirements:** R11, R12.
- **Dependencies:** none.
- **Files:** `Gemfile`, `Gemfile.lock`, `feature-flags.json`, `docs/documents/adr-0001-solid-queue-and-solid-cache.md`, `docs/documents/session-storage-cutover.md`, `spec/models/feature_spec.rb` (existing flag conventions).
- **Approach:**
  - Add the gem pinned to `v1.0.0`; add `registration_wizard` enabled for `development`, `test`, `servertest` only (KTD9).
  - Add an ADR amendment: registrations move to the database; update the cutover doc's storage table and rollback notes.
- **Test expectation:** none -- dependency, config and documentation only; the flag is exercised by U5 and U10.
- **Verification:** `bundle install` resolves, the app boots, the ADR describes the new storage.

### U2. Registration table and model

- **Goal:** Persist draft registrations in `candidate_registrations` with the domain methods the flow needs.
- **Requirements:** R9, R10, R14.
- **Dependencies:** U1.
- **Files:** `db/migrate/*_create_candidate_registrations.rb`, `db/schema.rb`, `app/models/candidates/registration.rb`, `app/models/candidates/registration/expirable.rb`, `spec/models/candidates/registration_spec.rb`, `spec/factories/candidate_registrations.rb`.
- **Approach:**
  - Columns per step attribute, `token`, `bookings_school_id` foreign key, `expires_at`, `email_confirmed_at`, `gitis_contact_id`, `completed_at`, `placement_request_id`; unique index on `token`, index on `expires_at`.
  - `belongs_to :school` (`Bookings::School`); `encrypts` on PII columns (KTD4); `Expirable` gives `expired?`, `touch_expiry` and `expired` scope.
  - Confirm the encryption keys are provisioned per environment before merging.
- **Patterns to follow:** existing models in `app/models/bookings/`; factories in `spec/factories`.
- **Test scenarios:**
  - A new registration gets a unique token and an `expires_at` 24 hours ahead.
  - `touch_expiry` extends `expires_at`; `expired` includes only past-due records.
  - A registration requires a school.
- **Verification:** migration runs and rolls back; model specs pass.

### U3. Step form objects

- **Goal:** One validating form object per step, with the same rules as today.
- **Requirements:** R1, R4.
- **Dependencies:** U2.
- **Files:** `app/models/candidates/registration/steps/*.rb`, `app/models/candidates/registration/dbs_requirements.rb`, `spec/models/candidates/registration/steps/*_spec.rb`, `config/candidate_form_options.yml` (read only).
- **Approach:**
  - Steps: `subject_and_date_information`, `personal_information`, `contact_information`, `education`, `teaching_preference`, `availability_preference`, `placement_preference`, `background_check`, each including `DfE::Wizard::Step`, with attributes, validations and `permitted_params`.
  - Port validation rules (lengths, email, postcode, word limits, school-dependent options) from the old step models; reuse `config/candidate_form_options.yml` and the DfE reference data source.
  - `DbsRequirements` is a plain object on the registration answering "met?".
  - Drop the old `creating_placement_request_from_registration_session` validation context; completion revalidates all steps through the wizard (U8).
- **Patterns to follow:** `spec/support/registration_step_shared_examples.rb` for the validation matrix.
- **Test scenarios:**
  - Each step accepts a valid example and rejects each invalid input the old step rejects (names over 50 characters, malformed email, bad postcode, objectives over 150 words).
  - Education: "Other" degree stage requires an explanation.
  - Teaching preference: subject choices must belong to the school's subjects, and the second choice can differ from the first.
  - Subject and date: a subject is required only when the date is subject-specific.
  - DBS: each combination of the school's DBS policy and the candidate's answer maps to met or unmet.
- **Verification:** step specs pass and cover the old rule set.

### U4. Wizard and flow graph

- **Goal:** Define step order, branching and state access in one place.
- **Requirements:** R1, R2, R3, R4, R5.
- **Dependencies:** U3.
- **Files:** `app/models/candidates/registration/wizard.rb`, `app/models/candidates/registration/state_store.rb`, `spec/models/candidates/registration/wizard_spec.rb`.
- **Approach:**
  - Execution note: start with a spike on the first two steps proving the `Repository::Model` repository, the graph and `NamedRoutes` work with a record found by token (KTD2, KTD5); stop and re-plan if not.
  - Confirm step order against `features/candidates/registrations/wizard.feature` and `registration_state.rb` (Assumptions).
  - Graph per the High-Level Technical Design, with predicates delegated to the registration model (KTD3, KTD6).
  - Add the gem's `before_next_step` hook for the "return to preview" behaviour (R3).
- **Test scenarios:**
  - Use the gem matchers: root step is the placement step for fixed schools and personal information otherwise.
  - Flexible schools get `availability_preference` after `placement_preference`; fixed schools do not.
  - A Gitis match leads to `sign_in`; no match or an already signed-in candidate skips it.
  - Unmet DBS leads to `unmet_requirements`; met leads to `application_preview`.
  - `valid_path_to?` is false for a later step when an earlier required step is empty.
  - With `return_to_review` set, saving a step goes to the preview.
- **Verification:** wizard spec passes; generated flow diagram (gem mermaid generator) matches the design diagram.

### U5. Routes, controllers and views for steps

- **Goal:** Candidates can walk the steps in the new namespace, behind the flag.
- **Requirements:** R1, R2, R3, R4, R8, R9, R11.
- **Dependencies:** U4.
- **Files:** `config/routes.rb`, `app/controllers/candidates/registration/steps_controller.rb`, `app/controllers/concerns/candidates/registration/current_registration.rb`, `app/views/candidates/registration/steps/*`, `app/helpers/candidates/school_helper.rb`, `spec/requests/candidates/registration/steps_spec.rb`.
- **Approach:**
  - Routes `get`/`patch` `/candidates/schools/:school_id/registration/:step` plus preview, confirmation and sign-in routes (KTD1).
  - `StepsController#show` and `#update` follow the gem's controller pattern: build the wizard, `save_current_step`, redirect to `next_step_path` or re-render. A `before_action` redirects unreachable steps (R2) and returns 404 when the flag is off (KTD9).
  - `CurrentRegistration` finds or builds the registration from `session[:registration_tokens][urn]`; an expired or unknown token renders the existing session-expired page (R8, KTD5).
  - Reuse the existing views' markup and copy; one partial per step; back links use `previous_step_path`.
  - `school_helper.rb` picks the entry path by flag.
- **Test scenarios:**
  - Flag off: new routes return 404 and the school page links to the old flow.
  - Flag on: the school page links to the new flow's first step.
  - A fixed school starts at subject and date; a flexible school starts at personal information.
  - Submitting invalid data re-renders the step with errors; valid data redirects to the next step.
  - Requesting a later step directly redirects to the first incomplete step.
  - Two schools in one session keep separate registrations.
  - An expired registration renders the session-expired page.
  - Integration: saving a step persists the record and extends `expires_at`.
- **Verification:** request specs pass; a manual click-through of every step in a browser matches the old flow.

### U6. Gitis pre-fill and sign-in

- **Goal:** Reproduce the matchback, verification code, read-only details and pre-fill behaviours.
- **Requirements:** R5.
- **Dependencies:** U5.
- **Files:** `app/models/candidates/registration/gitis_prefill.rb`, `app/controllers/candidates/registration/sign_ins_controller.rb`, `app/views/candidates/registration/sign_ins/*`, `spec/models/candidates/registration/gitis_prefill_spec.rb`, `spec/requests/candidates/registration/sign_ins_spec.rb`, `spec/support/sign_in_api.rb`.
- **Approach:**
  - `GitisPrefill#apply(contact)` copies contact details into the registration (via `Bookings::RegistrationContactMapper`) and sets `gitis_contact_id`; read-only state is derived from `gitis_contact_id` rather than a session subclass.
  - Sign-in controller issues the code (`GetIntoTeachingApiClient::CandidatesApi#create_candidate_access_token`), exchanges it, signs the candidate in and redirects to `contact_information` (reuse `Candidates::VerificationCode`).
  - A candidate already signed in with Gitis has the registration pre-filled at creation.
- **Test scenarios:**
  - A matching email offers sign-in; no match skips it.
  - A valid code signs the candidate in, applies pre-fill, makes personal details read-only and continues at contact information.
  - An invalid code re-renders with an error.
  - The magic-link verify route works as the old `verify/:school_id/:token/:uuid` does.
  - A signed-in candidate's pre-fill covers personal, contact, teaching preference and background check defaults as today.
- **Verification:** request and model specs pass against the fake Gitis client.

### U7. Application preview, confirmation email and magic link

- **Goal:** Check answers, then confirm the email address when required.
- **Requirements:** R3, R6, R8.
- **Dependencies:** U5, U6.
- **Files:** `app/controllers/candidates/registration/previews_controller.rb`, `app/controllers/candidates/registration/confirmations_controller.rb`, `app/jobs/candidates/registration/send_confirmation_job.rb`, `app/views/candidates/registration/previews/*`, `app/views/candidates/registration/confirmations/*`, `app/mailers` (reuse the existing confirmation mailer), `spec/requests/candidates/registration/*`, `spec/jobs/candidates/registration/send_confirmation_job_spec.rb`.
- **Approach:**
  - Preview uses the gem's check-answers presenter with change links carrying `return_to_review`.
  - Confirmation `create` goes straight to completion when signed in or `skip_candidate_confirmation_emails` is on; otherwise it enqueues `SendConfirmationJob` on Solid Queue. Keep `invisible_captcha` on the form.
  - `generates_token_for :email_confirmation` on the registration (KTD7); clicking the link marks `email_confirmed_at` and completes.
  - A resend route re-enqueues the email, throttled with `rate_limit` per registration and recipient.
  - Redact the confirmation token from request logs and send `Referrer-Policy: no-referrer` on the confirmation page.
- **Test scenarios:**
  - Preview shows every answer and a change link per step; saving a change returns to the preview.
  - Unsigned-in candidate: submit enqueues the email; the page asks them to check their inbox.
  - Signed-in candidate and the skip flag both bypass the email.
  - A valid token completes; an expired, tampered or unknown token renders session-expired.
  - Resend sends a second email; the honeypot field blocks bots.
- **Verification:** request and job specs pass.

### U8. Idempotent completion and notifications

- **Goal:** Create the placement request, update Gitis and notify once.
- **Requirements:** R7, R10.
- **Dependencies:** U7.
- **Files:** `app/models/candidates/registration/completable.rb`, `app/jobs/candidates/registration/notify_job.rb`, `app/models/bookings/placement_request.rb`, `app/models/bookings/candidate.rb`, `spec/models/candidates/registration/completable_spec.rb`, `spec/jobs/candidates/registration/notify_job_spec.rb`.
- **Approach:**
  - `Registration#complete` follows KTD8: lock, return early if `completed_at`, validate every step through the wizard, create or update the `Bookings::Candidate`, create the placement request with the non-PII attributes, record `placement_request_id` and `completed_at`; then enqueue `GitisSyncJob` and `NotifyJob`.
  - `GitisSyncJob` writes to Gitis, is keyed to the placement request, skips if already synced, and retries on failure. `NotifyJob` emails the school and candidate (reusing the existing mailers); the registration is deleted only after both jobs succeed, so no PII remains (R10, R14).
  - Execution note: write the concurrency test first.
- **Test scenarios:**
  - Completing a valid registration creates exactly one placement request with the expected attributes.
  - A second call (double click, revisited link) returns the same placement request and enqueues nothing new.
  - Two concurrent completions create one placement request.
  - An invalid registration is not completed and surfaces the failing step.
  - A Gitis failure leaves the placement request committed; `GitisSyncJob` retries without creating duplicates.
  - After notification, the registration record is gone.
- **Verification:** model and job specs pass; the parity spec (U10) shows identical output to the old flow.

### U9. Expiry, cleanup and PII controls

- **Goal:** Draft data cannot linger, and the new table meets the privacy rules.
- **Requirements:** R10, R14.
- **Dependencies:** U2.
- **Files:** `app/jobs/candidates/registration/expire_job.rb`, `config/recurring.yml`, `config/analytics.yml`, `config/analytics_hidden_pii.yml`, `config/initializers/filter_parameter_logging.rb`, `spec/jobs/candidates/registration/expire_job_spec.rb`.
- **Approach:**
  - `ExpireJob` deletes expired registrations in batches; schedule it hourly under every environment in `config/recurring.yml`.
  - Add the table's columns to `config/analytics.yml` and its PII columns to `config/analytics_hidden_pii.yml`, then run `rake dfe:analytics:check`.
  - Add the step attribute names to parameter filtering so step submissions are not logged.
  - Record the Infrastructure backup-retention review and its outcome; it must be documented before production cutover.
- **Test scenarios:**
  - Expired registrations are deleted; live and recently touched ones remain.
  - Large batches are processed in chunks.
  - The analytics check passes with the new table.
  - A step submission's PII does not appear in the request log.
- **Verification:** job spec and the analytics check pass.

### U10. Journey and parity tests

- **Goal:** Prove both flows give candidates the same journey and outcome.
- **Requirements:** R13.
- **Dependencies:** U8, U9.
- **Files:** `features/candidates/registrations/*.feature`, `features/step_definitions/candidates/registrations/*`, `features/support/env.rb`, `spec/features/candidates/registration_parity_spec.rb`.
- **Approach:**
  - Make the Cucumber step definitions flow-agnostic through a small path helper keyed on the flag, then run the registration features against both flows in CI (a matrix or a tag run twice).
  - Add a parity spec that submits the same inputs through each flow with the fake Gitis client and compares the placement request attributes, Gitis payload and sent emails.
- **Test scenarios:**
  - Every existing registration feature passes on both flows.
  - Parity: the same fixed-school inputs and the same flexible-school inputs produce equal placement requests, Gitis payloads and emails.
  - Parity for the signed-in path and the unmet-DBS outcome.
- **Verification:** `bundle exec cucumber features/candidates/registrations` and the parity spec pass for both flows.

### U11. Cutover and removal of the old flow

- **Goal:** Make the new flow the only flow and delete the old one.
- **Requirements:** R12.
- **Dependencies:** U10, plus a soak period in which the flag is on in production and completion counts match the old flow.
- **Files:** `feature-flags.json`, `config/routes.rb`, `app/controllers/candidates/registrations/`, `app/controllers/candidates/registrations_controller.rb`, `app/controllers/concerns/candidates/registrations/`, `app/services/candidates/registrations/`, `app/jobs/candidates/registrations/`, `app/views/candidates/registrations/`, matching specs and features, `config/initializers/session_store.rb`, `docs/documents/`.
- **Approach:**
  - Step 1 (cutover): enable the flag in staging, then production; leave the old routes in place for rollback.
  - Step 2 (removal, a separate PR after the soak): delete the old controllers, services, jobs, views, specs and the `registration_cache` store; remove the flag and its checks; collapse the shared Cucumber path helper; update the ADR and cutover doc.
  - Leave the old jobs in place until no queued jobs remain.
- **Test scenarios:** Test expectation: none -- removal; the remaining suite proves nothing referenced the old code.
- **Verification:** the full suite, rubocop and `rake dfe:analytics:check` pass; no references to the old namespace remain.

---

## Verification Contract

| Gate | Command | Applies to |
|---|---|---|
| Unit and request specs | `bundle exec rspec spec/models/candidates spec/requests/candidates spec/jobs/candidates` | U2-U9 |
| Journey features | `bundle exec cucumber features/candidates/registrations` (both flows) | U10, U11 |
| Parity | `bundle exec rspec spec/features/candidates/registration_parity_spec.rb` | U10 |
| Lint | `bundle exec rubocop` | every unit |
| Analytics PII check | `bundle exec rake dfe:analytics:check` | U9, U11 |
| Full suite | `bundle exec rspec` and `bundle exec cucumber` | before U11 |

## Definition of Done

- Global: R1-R14 hold; the full suite and lint pass; no abandoned-attempt code is left in the diff.
- U1-U10: each unit's verification passes and the flag-off behaviour is unchanged from today.
- Cutover: the flag is on in production, completion counts for the new flow match the old flow's expectation during the soak, and in-flight cache registrations have expired.
- U11: the old flow, its cache store and the flag are gone, and the ADR and cutover documents describe the final state.
