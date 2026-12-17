module Candidates
  class Registration
    # The emailed link works from any browser, so it identifies the registration by its signed token alone.
    class ConfirmationLinksController < ApplicationController
      include CurrentRegistration

      before_action { response.set_header("Referrer-Policy", "no-referrer") }

      def show
        registration = Candidates::Registration.unexpired.find_by_token_for(:email_confirmation, params[:token])

        if registration && registration.school == @school
          unless registration.wizard.complete?
            redirect_to registration.wizard.first_incomplete_step_path
            return
          end

          registration.update!(email_confirmed_at: Time.current)
          self.current_candidate = registration.complete(host: request.host).candidate
          redirect_to candidates_school_registration_completion_path(@school)
        else
          render_expired
        end
      rescue Registration::Completable::Incomplete
        redirect_to Candidates::Registration::Wizard.new(registration: registration).first_incomplete_step_path
      end
    end
  end
end
