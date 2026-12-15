module Candidates
  class Registration
    # Reads and writes only the wizard's answer columns, never identifiers or timestamps.
    class Repository < DfE::Wizard::Repository::Model
      ANSWERS = %i[
        first_name last_name email building street town_or_city county postcode phone
        degree_stage degree_stage_explaination degree_subject teaching_stage
        subject_first_choice subject_second_choice objectives availability has_dbs_check
        bookings_placement_date_id bookings_subject_id
      ].freeze

      def readable_attributes
        ANSWERS
      end
    end
  end
end
