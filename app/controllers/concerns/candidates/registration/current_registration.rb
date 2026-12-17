module Candidates
  class Registration
    # Maps the browser to its in-progress registration for the current school.
    # The cookie holds only a random token; everything else lives in the database.
    module CurrentRegistration
      extend ActiveSupport::Concern

      included do
        include GitisAuthentication

        before_action :require_registration_wizard
        before_action :set_school
        helper_method :current_registration, :candidate_signed_in?
      end

    private

      def require_registration_wizard
        head :not_found unless Feature.enabled?(:registration_wizard)
      end

      def set_school
        @school = Bookings::School.find_by!(urn: params[:school_id])
      end

      def current_registration
        @current_registration ||= (find_registration || @school.candidate_registrations.new).tap do |registration|
          registration.prefill_from(current_contact) if current_contact
        end
      end

      # A different candidate signing in must not inherit someone else's in-progress registration.
      def delete_registration_sessions!
        cookies.delete(:registrations)
        @current_registration = nil
      end

      def render_expired
        clear_expired_registration_token
        render 'candidates/registrations/placement_requests/session_expired'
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

      def clear_expired_registration_token
        return unless registration_token.present? && find_registration.nil?

        registrations = registrations_cookie.except(@school.urn.to_s)
        if registrations.empty?
          cookies.delete(:registrations)
        else
          cookies.encrypted[:registrations] = {
            value: registrations,
            expires: Candidates::Registration::Expirable::LIFETIME.from_now,
            httponly: true, secure: Rails.env.production?, same_site: :lax
          }
        end
      end
    end
  end
end
