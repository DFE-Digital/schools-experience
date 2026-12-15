module Candidates
  class Registration
    class StepsController < ApplicationController
      include CurrentRegistration

      before_action :render_expired, if: :registration_expired?

      def show
        return redirect_to wizard.first_incomplete_step_path unless wizard.valid_path_to_current_step?

        @step = wizard.current_step
        @step_id = wizard.current_step_name
      end

      def update
        if wizard.save_current_step
          remember_registration
          redirect_to after_save_path
        else
          @step = wizard.current_step
          @step_id = wizard.current_step_name
          render :show, status: 422
        end
      end

    private

      def wizard
        @wizard ||= Wizard.new(
          registration: current_registration,
          current_step: params[:step].to_sym,
          current_step_params: params
        )
      end

      def after_save_path
        return candidates_school_registration_sign_in_path(@school) if match_with_existing_candidate?

        wizard.next_step ? wizard.next_step_path : candidates_school_registration_preview_path(@school)
      end

      # An unverified email that matches a Get Into Teaching record must be verified before we go on.
      def match_with_existing_candidate?
        wizard.current_step_name == :personal_information && !candidate_signed_in? &&
          verification_code.issue_verification_code
      end

      def verification_code
        Candidates::VerificationCode.new(
          email: current_registration.email,
          firstname: current_registration.first_name,
          lastname: current_registration.last_name
        )
      end

      def render_expired
        render 'candidates/registrations/placement_requests/session_expired'
      end
    end
  end
end
