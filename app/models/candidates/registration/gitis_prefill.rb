module Candidates
  class Registration
    # Fills a registration from the candidate's Get Into Teaching record once they have
    # verified their email, locking the identity fields they can no longer change.
    module GitisPrefill
      IDENTITY = %w[first_name last_name email].freeze

      def prefill_from(contact)
        return if gitis_contact_id == contact.candidate_id

        mapper = Bookings::RegistrationContactMapper.new(nil, contact)

        assign_attributes(mapper.contact_to_personal_information.compact_blank.slice(*IDENTITY))
        assign_attributes(blanks_only(mapper.contact_to_contact_information))
        assign_attributes(blanks_only(mapper.contact_to_teaching_preference))
        assign_attributes(has_dbs_check: mapper.contact_to_background_check['has_dbs_check']) if has_dbs_check.nil?
        assign_attributes(gitis_contact_id: contact.candidate_id, read_only: true, email_confirmed_at: Time.zone.now)
      end

    private

      def blanks_only(attributes)
        attributes.compact_blank.reject { |column, _| self[column].present? }
      end
    end
  end
end
