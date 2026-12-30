module Candidates
  module Registrations
    class PlacementRequestConfirmationsController < RegistrationsController
      skip_before_action :ensure_step_permitted!

      def show
        registration_session = RegistrationStore.instance.retrieve! params[:uuid]

        if registration_session.completed?
          redirect_to candidates_school_registrations_placement_request_path(
            registration_session.school, uuid: registration_session.uuid
          )
        else
          @uuid = registration_session.uuid
          @school_name = registration_session.school_name
        end
      rescue RegistrationStore::SessionNotFound
        render 'candidates/registrations/placement_requests/session_expired'
      end
    end
  end
end
