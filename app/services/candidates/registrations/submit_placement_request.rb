module Candidates
  module Registrations
    class SubmitPlacementRequest
      def initialize(registration_session, contact:, cancellation_url:, placement_url:)
        @registration_session = registration_session
        @contact = contact
        @cancellation_url = cancellation_url
        @placement_url = placement_url
      end

      # Returns the candidate so the caller can sign them in.
      def call
        candidate = Bookings::Candidate.create_or_update_from_registration_session! \
          @registration_session,
          @contact

        placement_request = candidate.placement_requests.create_from_registration_session! \
          @registration_session

        Bookings::Gitis::SchoolExperience.from_placement_request(placement_request, :requested)
          .write_to_gitis_contact(candidate.gitis_uuid)

        @registration_session.flag_as_completed!
        RegistrationStore.instance.store! @registration_session

        PlacementRequestJob.perform_later \
          @registration_session.uuid,
          @cancellation_url.call(placement_request),
          @placement_url.call(placement_request)

        candidate
      end
    end
  end
end
