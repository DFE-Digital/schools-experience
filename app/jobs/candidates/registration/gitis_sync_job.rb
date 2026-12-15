module Candidates
  class Registration
    # Records the request on the candidate's Gitis record. Retries until it succeeds,
    # then hands over to NotifyJob. The registration is gone once notified, so a late retry is a no-op.
    class GitisSyncJob < ApplicationJob
      queue_as :default

      def perform(registration_id, host:)
        registration = Candidates::Registration.find_by(id: registration_id) or return
        request = registration.placement_request

        Bookings::Gitis::SchoolExperience.from_placement_request(request, :requested)
          .write_to_gitis_contact(request.candidate.gitis_uuid)

        NotifyJob.perform_later(registration.id, host: host)
      end
    end
  end
end
