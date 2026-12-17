module Candidates
  class Registration
    # Presents a registration's answers for the check-your-answers page and the notification emails.
    class Preview
      attr_reader :registration

      delegate :school, :first_name, :last_name, :email, :phone, :building, :street, :town_or_city,
        :county, :postcode, :degree_subject, :teaching_stage, :subject_first_choice,
        :subject_second_choice, :objectives, :availability, :read_only?, :placement_date, :subject,
        to: :registration
      delegate :name, to: :school, prefix: true

      def initialize(registration)
        @registration = registration
      end

      def full_name
        [first_name, last_name].join(' ')
      end

      def full_address
        [building, street, town_or_city, county, postcode].compact_blank.join(', ')
      end

      def fixed_dates?
        school.availability_preference_fixed?
      end

      def degree_stage
        [registration.degree_stage, registration.degree_stage_explaination].compact_blank.join(' - ')
      end

      def dbs_check_document
        registration.has_dbs_check ? 'Yes' : 'No'
      end

      def teaching_subject_first_choice
        subject_first_choice
      end

      def teaching_subject_second_choice
        subject_second_choice
      end

      def placement_outcome
        objectives
      end

      def placement_availability_description
        fixed_dates? ? placement_date.to_s : availability
      end
    end
  end
end
