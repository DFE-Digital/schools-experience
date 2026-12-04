# Candidate notifications

## Request confirmation emails

The link in a candidate's confirmation email opens a read-only page at
`/candidates/registrations/placement_requests/:uuid`. Existing email links at
`/candidates/confirm/:uuid` open the same page. Both GET routes use
`Candidates::Registrations::PlacementRequestConfirmationsController#show`.
Neither GET submits the request or signs the candidate in.

The candidate must select **Confirm and send request** to submit a POST. They
can select **Do not send this request** to return to the service start page
without submitting, or simply close the page.

Confirmation and notification delivery take a PostgreSQL transaction-scoped
advisory lock for the registration UUID. This serializes duplicate submissions
and duplicate notification jobs. The placement request job is queued only after
the confirmation transaction commits. Once both notification jobs have been queued,
the registration is deleted. A placement request job whose registration is
missing or expired is discarded rather than retried; other errors retain the
normal job retry behaviour.

## Service start page notification

The service can display a notification on the service start page. The notification is displayed above the content of the page and below the GOV UK header and phase banner.

The content can be edited from within the template [app/views/shared/candidates/_alert_notification.html.erb](../../app/views/shared/candidates/_alert_notification.html.erb).

The template is loaded in from within the views and whether the notification is displayed is controlled centrally by the `ApplicationController` but can be overridden by any inheriting `Controller`. If the notification needs to be turned of globally the file [app/controllers/application_controller.rb](../../app/controllers/application_controller.rb#L37) will need to be set to `false`. 
