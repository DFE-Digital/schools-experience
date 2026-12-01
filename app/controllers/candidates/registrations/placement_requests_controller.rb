module Candidates
  module Registrations
    class PlacementRequestsController < RegistrationsController
      skip_before_action :ensure_step_permitted!

      def show
        @school_name = Bookings::School.find_by!(urn: params[:school_id]).name
      end

      def create
        placement_request = nil
        draft = Candidates::RegistrationDraft.active.find_by!(uuid: params[:uuid])

        draft.with_lock do
          raise ActiveRecord::RecordNotFound unless draft.expires_at.future?

          registration_session = draft.registration_session

          unless draft.completed?
            self.current_candidate = Bookings::Candidate.create_or_update_from_registration_session! \
              registration_session,
              current_contact

            placement_request = current_candidate.placement_requests.create_from_registration_session! \
              registration_session

            Bookings::Gitis::SchoolExperience.from_placement_request(placement_request, :requested)
              .write_to_gitis_contact(current_candidate.gitis_uuid)

            registration_session.flag_as_completed!
            draft.save_registration!(registration_session)
          end
        end

        if placement_request
          PlacementRequestJob.perform_later \
            draft.uuid,
            cancellation_url(placement_request),
            placement_url(placement_request)
        end

        redirect_to candidates_school_registrations_placement_request_path \
          draft.registration_session.school,
          uuid: draft.uuid
      rescue ActiveRecord::RecordNotFound
        render :session_expired
      rescue RegistrationSession::StepNotFound
        @current_registration = draft.registration_session
        redirect_to next_step_path
      end

    private

      def cancellation_url(placement_request)
        candidates_cancel_url(placement_request.token)
      end

      def placement_url(placement_request)
        schools_placement_request_url(placement_request)
      end
    end
  end
end
