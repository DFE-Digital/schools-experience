module Candidates
  class Registration
    class PreviewsController < ApplicationController
      include CurrentRegistration

      before_action :render_expired, if: :registration_expired?
      before_action :require_complete_registration

      def show
        @preview = Preview.new(current_registration)
      end

    private

      def require_complete_registration
        wizard = current_registration.wizard
        redirect_to wizard.first_incomplete_step_path unless wizard.complete?
      end
    end
  end
end
