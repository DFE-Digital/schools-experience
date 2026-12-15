module Candidates
  class Registration
    # Maps the browser to its in-progress registration for the current school.
    # The cookie holds only a random token; everything else lives in the database.
    module CurrentRegistration
      extend ActiveSupport::Concern

      included do
        before_action :set_school
        helper_method :current_registration, :candidate_signed_in?
      end

    private

      def set_school
        @school = Bookings::School.find_by!(urn: params[:school_id])
      end

      def current_registration
        @current_registration ||= find_registration || @school.candidate_registrations.new
      end

      def candidate_signed_in?
        current_registration.email_confirmed_at?
      end

      def registration_expired?
        registration_token.present? && find_registration.nil?
      end

      def find_registration
        return if registration_token.blank?

        @school.candidate_registrations.unexpired.find_by(token: registration_token)
      end

      def remember_registration
        cookies.encrypted[:registrations] = {
          value: registrations_cookie.merge(@school.urn.to_s => current_registration.token),
          expires: Candidates::Registration::Expirable::LIFETIME.from_now,
          httponly: true, secure: Rails.env.production?, same_site: :lax
        }
      end

      def registration_token
        registrations_cookie[@school.urn.to_s]
      end

      def registrations_cookie
        cookies.encrypted[:registrations].presence || {}
      end
    end
  end
end
