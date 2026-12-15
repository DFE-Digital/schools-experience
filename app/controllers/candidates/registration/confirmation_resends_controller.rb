module Candidates
  class Registration
    class ConfirmationResendsController < ApplicationController
      include CurrentRegistration

      before_action :render_expired, if: :registration_expired?
      rate_limit to: 3, within: 1.hour, by: -> { registration_token.to_s }, with: -> { head :too_many_requests }

      def create
        SendConfirmationJob.perform_later(current_registration.id, host: request.host)
        redirect_to candidates_school_registration_confirmation_path(@school)
      end
    end
  end
end
