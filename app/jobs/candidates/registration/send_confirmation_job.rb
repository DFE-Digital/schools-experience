module Candidates
  class Registration
    class SendConfirmationJob < ApplicationJob
      queue_as :default

      def perform(registration_id, host:)
        registration = Candidates::Registration.unexpired.find_by(id: registration_id) or return

        NotifyEmail::CandidateMagicLink.new(
          to: registration.email,
          school_name: registration.school.name,
          confirmation_link: confirmation_link(registration, host)
        ).despatch_later!
      end

    private

      def confirmation_link(registration, host)
        Rails.application.routes.url_helpers.candidates_school_registration_confirmation_link_url(
          registration.school.urn, token: registration.generate_token_for(:email_confirmation), host: host
        )
      end
    end
  end
end
