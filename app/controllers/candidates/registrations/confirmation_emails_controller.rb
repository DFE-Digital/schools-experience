module Candidates
  module Registrations
    class ConfirmationEmailsController < RegistrationsController
      invisible_captcha only: [:create], timestamp_threshold: 1.second

      def show
        @email = current_registration.email
        @school_name = current_registration.school.name
        @resend_link = candidates_school_registrations_resend_confirmation_email_path
      end

      def create
        sign_in_candidate if !candidate_signed_in? && Feature.enabled?(:skip_candidate_confirmation_emails)

        if candidate_signed_in?
          submit_placement_request
          redirect_to candidates_school_registrations_placement_request_path \
            current_registration.school,
            uuid: current_registration.uuid
        else
          send_confirmation_email
        end
      rescue RegistrationSession::NotCompletedError
        # We can get here if the school changes their date format while the
        # candidate is applying, or we push a code change mid way through a
        # registration.
        redirect_to next_step_path(current_registration)
      end

    private

      def sign_in_candidate
        self.current_candidate = Bookings::Candidate.create_or_update_from_registration_session! \
          current_registration,
          current_contact
      end

      def submit_placement_request
        self.current_candidate = SubmitPlacementRequest.new(
          current_registration,
          contact: current_contact,
          cancellation_url: ->(placement_request) { candidates_cancel_url(placement_request.token) },
          placement_url: ->(placement_request) { schools_placement_request_url(placement_request) }
        ).call
      end

      def send_confirmation_email
        current_registration.flag_as_pending_email_confirmation!
        RegistrationStore.instance.store! current_registration

        SendEmailConfirmationJob.perform_later \
          registration_uuid: current_registration.uuid,
          host: request.host

        redirect_to candidates_school_registrations_confirmation_email_path
      end
    end
  end
end
