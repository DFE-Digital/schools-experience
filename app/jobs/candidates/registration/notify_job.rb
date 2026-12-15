module Candidates
  class Registration
    # Emails the school and the candidate, then deletes the registration so no personal data lingers.
    class NotifyJob < ApplicationJob
      queue_as :default

      def perform(registration_id, host:)
        registration = Candidates::Registration.find_by(id: registration_id) or return
        request = registration.placement_request
        preview = Preview.new(registration)
        urls = Rails.application.routes.url_helpers
        options = { host: host }

        NotifyEmail::SchoolRequestConfirmationLinkOnly.new(
          to: registration.school.notification_emails,
          school_name: registration.school.name,
          placement_request_url: urls.schools_placement_request_url(request, **options)
        ).despatch_later!

        NotifyEmail::CandidateRequestConfirmationNoPii.from_application_preview(
          registration.email, preview, urls.candidates_cancel_url(request.token, **options)
        ).despatch_later!

        registration.destroy!
      end
    end
  end
end
