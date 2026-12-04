module Candidates
  module Registrations
    class PlacementRequestJob < ApplicationJob
      queue_as :default
      self.enqueue_after_transaction_commit = true
      discard_on RegistrationStore::SessionNotFound

      def perform(uuid, cancellation_url, placement_request_url)
        RegistrationStore.instance.with_lock(uuid) do
          registration_session = RegistrationStore.instance.retrieve! uuid
          application_preview  = ApplicationPreview.new registration_session

          NotifyEmail::SchoolRequestConfirmationLinkOnly.new(
            to: registration_session.school.notification_emails,
            school_name: registration_session.school_name,
            placement_request_url: placement_request_url
          ).despatch_later!

          NotifyEmail::CandidateRequestConfirmationNoPii.from_application_preview(
            registration_session.email,
            application_preview,
            cancellation_url
          ).despatch_later!

          RegistrationStore.instance.delete! registration_session.uuid
        end
      end
    end
  end
end
