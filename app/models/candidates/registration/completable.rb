module Candidates
  class Registration
    # Turns a finished registration into a placement request, exactly once.
    module Completable
      class Incomplete < StandardError; end

      PLACEMENT_REQUEST_ATTRIBUTES = %i[
        objectives availability bookings_placement_date_id bookings_subject_id degree_stage
        degree_stage_explaination degree_subject teaching_stage subject_first_choice
        subject_second_choice has_dbs_check bookings_school_id
      ].freeze

      def completed?
        completed_at?
      end

      # The row lock makes a double click, a revisited link or a second worker return the same request.
      def complete(host:, contact: nil)
        with_lock do
          next placement_request if completed?

          raise Incomplete unless wizard.complete?

          candidate = Bookings::Candidate.create_or_update_from_registration_session!(self, contact)
          request = candidate.placement_requests.create_from_registration!(placement_request_attributes)

          update!(placement_request: request, completed_at: Time.current)
          GitisSyncJob.perform_later(id, host: host)
          request
        end
      end

      def wizard
        Wizard.new(registration: self)
      end

      # The Gitis contact mapper reads answers through these step-shaped views.
      def personal_information = self
      def contact_information = self
      def education = self
      def teaching_preference = self
      def background_check = self

    private

      def placement_request_attributes
        attributes.symbolize_keys.slice(*PLACEMENT_REQUEST_ATTRIBUTES).compact.merge(urn: school.urn)
      end
    end
  end
end
