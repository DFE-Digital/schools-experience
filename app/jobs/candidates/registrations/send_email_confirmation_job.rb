module Candidates
  module Registrations
    class SendEmailConfirmationJob < ApplicationJob
      queue_as :default

      # Keyword arguments are stored by name so Mission Control can filter them.
      def perform(registration_uuid:, host:)
        uuid = registration_uuid
        registration_session = RegistrationStore.instance.retrieve! uuid

        notification = NotifyEmail::CandidateMagicLink.new \
          to: registration_session.email,
          school_name: registration_session.school.name,
          confirmation_link: confirmation_link(uuid, host)

        notification.despatch_later!
      end

    private

      def confirmation_link(uuid, host)
        Rails.application.routes.url_helpers.candidates_registrations_placement_request_url \
          uuid: uuid,
          host: host
      end
    end
  end
end
