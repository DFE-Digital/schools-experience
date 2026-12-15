module Candidates
  class Registration
    # Whether the school's DBS policy allows this candidate to apply.
    class DbsRequirements
      def initialize(registration, has_dbs_check: registration.has_dbs_check)
        @registration = registration
        @has_dbs_check = has_dbs_check
      end

      def met?
        @has_dbs_check == true ||
          policy == 'notrequired' ||
          school.profile&.dbs_fee_amount_pounds? ||
          (policy == 'inschool' && !in_school?)
      end

    private

      def school
        @registration.school
      end

      def policy
        school.profile&.dbs_policy_conditions
      end

      def in_school?
        if school.availability_preference_fixed
          @registration.placement_date&.virtual == false
        else
          school.experience_type == 'inschool'
        end
      end
    end
  end
end
