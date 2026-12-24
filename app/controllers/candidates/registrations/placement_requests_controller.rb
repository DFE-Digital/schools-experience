module Candidates
  module Registrations
    class PlacementRequestsController < RegistrationsController
      skip_before_action :ensure_step_permitted!

      def show
        @school_name = Bookings::School.find_by!(urn: params[:school_id]).name
      end

      def create
        registration_session = RegistrationStore.instance.retrieve! params[:uuid]
        submit_request(registration_session) unless registration_session.completed?

        redirect_to candidates_school_registrations_placement_request_path \
          registration_session.school,
          uuid: registration_session.uuid
      rescue RegistrationStore::SessionNotFound
        render :session_expired
      rescue RegistrationSession::StepNotFound
        @current_registration = registration_session
        redirect_to next_step_path
      end

    private

      def submit_request(registration_session)
        self.current_candidate = SubmitPlacementRequest.new(
          registration_session,
          contact: current_contact,
          cancellation_url: method(:cancellation_url),
          placement_url: method(:placement_url)
        ).call
      end

      def cancellation_url(placement_request)
        candidates_cancel_url(placement_request.token)
      end

      def placement_url(placement_request)
        schools_placement_request_url(placement_request)
      end
    end
  end
end
