module Candidates
  class Registration
    class StepsController < ApplicationController
      include CurrentRegistration

      before_action :require_registration_wizard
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
        wizard.next_step ? wizard.next_step_path : candidates_school_registration_preview_path(@school)
      end

      def require_registration_wizard
        head :not_found unless Feature.enabled?(:registration_wizard)
      end

      def render_expired
        render 'candidates/registrations/placement_requests/session_expired'
      end
    end
  end
end
