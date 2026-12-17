module Candidates
  class Registration
    class StepsController < ApplicationController
      include CurrentRegistration

      before_action :normalize_step
      before_action :render_expired, if: :registration_expired?

      def show
        return redirect_to wizard.first_incomplete_step_path unless wizard.valid_path_to_current_step?

        @step = wizard.current_step
        @step_id = wizard.current_step_name
        render :unmet_requirements if unmet_requirements?
      end

      def update
        if wizard.save_current_step
          remember_registration
          return render :unmet_requirements if unmet_requirements?

          redirect_to after_save_path
        else
          @step = wizard.current_step
          @step_id = wizard.current_step_name
          render :show, status: 422
        end
      end

    private

    def normalize_step
      params[:step] = params[:step].tr("-", "_")
    end

      def unmet_requirements?
        wizard.current_step_name == :background_check && !wizard.requirements_met?
      end

      def wizard
        @wizard ||= Wizard.new(
          registration: current_registration,
          current_step: params[:step].to_sym,
          current_step_params: params
        )
      end

      def after_save_path
        return candidates_school_registration_sign_in_path(@school) if match_with_existing_candidate?

        return candidates_school_registration_preview_path(@school) if params[:change].present? || wizard.next_step.nil?

        wizard.next_step_path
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
    end
  end
end
