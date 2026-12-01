module Candidates
  module Registrations
    class ResendConfirmationEmailsController < RegistrationsController
      def create
        draft = Candidates::RegistrationDraft.active.find_by!(uuid: current_registration.uuid)

        if draft.pending_email_confirmation?
          SendEmailConfirmationJob.perform_later \
            draft.uuid,
            request.host

          redirect_to candidates_school_registrations_confirmation_email_path
        else
          render 'shared/session_expired'
        end
      rescue ActiveRecord::RecordNotFound => e
        Sentry.capture_exception(e)

        render 'shared/session_expired'
      end
    end
  end
end
