module Candidates
  class Registration
    class ConfirmationsController < ApplicationController
      include CurrentRegistration

      invisible_captcha only: [:create], timestamp_threshold: 1.second

      before_action :render_expired, if: :registration_expired?
      before_action :require_complete_registration

      def show
        @email = current_registration.email
      end

      def create
        if candidate_signed_in? || Feature.enabled?(:skip_candidate_confirmation_emails)
          complete_registration
        else
          SendConfirmationJob.perform_later(current_registration.id, host: request.host)
          redirect_to candidates_school_registration_confirmation_path(@school)
        end
      end

    private

      def complete_registration
        request = current_registration.complete(contact: current_contact, host: self.request.host)
        self.current_candidate = request.candidate
        redirect_to candidates_school_registration_completion_path(@school)
      end

      def require_complete_registration
        wizard = current_registration.wizard
        redirect_to wizard.first_incomplete_step_path unless wizard.complete?
      end
    end
  end
end
