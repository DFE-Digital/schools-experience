# Candidate notifications

## Request confirmation emails

The link in a candidate's confirmation email opens a read-only page at
`/candidates/confirm/:uuid`, served by
`Candidates::Registrations::PlacementRequestConfirmationsController#show`.
The GET does not submit the request or sign the candidate in. Candidates who
are already signed in, or who skip email confirmation, have already confirmed by
selecting **Accept and send** and do not see this page.

The candidate must select **Confirm and send request** to submit a POST to
`/candidates/registrations/placement_requests`, with the registration UUID in
the form. They
can select **Do not send this request** to return to the service start page
without submitting, or simply close the page.

Once both notification jobs have been queued,
the registration is deleted. A placement request job whose registration is
missing or expired is discarded rather than retried; other errors retain the
normal job retry behaviour.

## Service start page notification

The service can display a notification on the service start page. The notification is displayed above the content of the page and below the GOV UK header and phase banner.

The content can be edited from within the template [app/views/shared/candidates/_alert_notification.html.erb](../../app/views/shared/candidates/_alert_notification.html.erb).

The template is loaded in from within the views and whether the notification is displayed is controlled centrally by the `ApplicationController` but can be overridden by any inheriting `Controller`. If the notification needs to be turned of globally the file [app/controllers/application_controller.rb](../../app/controllers/application_controller.rb#L37) will need to be set to `false`. 
