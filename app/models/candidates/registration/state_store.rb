module Candidates
  class Registration
    # Branching questions the wizard graph asks about the registration.
    class StateStore
      include DfE::Wizard::StateStore

      def fixed_dates?
        repository.record.school.availability_preference_fixed?
      end
    end
  end
end
