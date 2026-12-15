module Candidates
  class Registration
    class SignInsController < ApplicationController
      include CurrentRegistration

      before_action :require_personal_information

      def show
        @verification_code = verification_code
      end

      def create
        verification_code.issue_verification_code
        redirect_to candidates_school_registration_sign_in_path(@school)
      end

      def update
        @verification_code = Candidates::VerificationCode.new(verification_code_params)

        if (candidate_data = @verification_code.exchange)
          sign_in_and_continue(candidate_data)
        else
          render :show, status: 422
        end
      end

    private

      def sign_in_and_continue(candidate_data)
        self.current_candidate = Bookings::Candidate.find_or_create_from_gitis_contact!(candidate_data).tap do |candidate|
          candidate.update(confirmed_at: Time.zone.now)
        end

        @current_registration = nil
        current_registration.save!
        remember_registration
        redirect_to candidates_school_registration_step_path(@school, :contact_information)
      end

      def verification_code
        Candidates::VerificationCode.new(
          email: current_registration.email,
          firstname: current_registration.first_name,
          lastname: current_registration.last_name
        )
      end

      def verification_code_params
        params.require(:candidates_verification_code).permit(:code, :email, :firstname, :lastname)
      end

      def require_personal_information
        redirect_to candidates_school_registration_step_path(@school, :personal_information) if current_registration.email.blank?
      end
    end
  end
end
