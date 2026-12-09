module Candidates
  module Registrations
    class SendEmailConfirmationJob < ApplicationJob
      # GSE Solid Queue Pilot U2; remove in PR 3 when the global adapter switches.
      self.queue_adapter = :solid_queue

      queue_as :default

      # Persist named keys for Mission Control filtering while keeping existing callers positional.
      def self.perform_later(uuid, host)
        super({ registration_uuid: uuid, host: host })
      end

      def perform(arguments, host = nil)
        if host.nil? && arguments.is_a?(Hash)
          uuid = arguments.fetch(:registration_uuid)
          host = arguments.fetch(:host)
        else
          uuid = arguments
        end

        registration_session = RegistrationStore.instance.retrieve! uuid

        notification = NotifyEmail::CandidateMagicLink.new \
          to: registration_session.email,
          school_name: registration_session.school.name,
          confirmation_link: confirmation_link(uuid, host)

        notification.despatch_later!
      end

    private

      def confirmation_link(uuid, host)
        Rails.application.routes.url_helpers.candidates_confirm_url \
          uuid: uuid,
          host: host
      end
    end
  end
end
