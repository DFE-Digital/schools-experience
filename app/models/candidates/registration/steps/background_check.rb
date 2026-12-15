module Candidates
  class Registration
    module Steps
      class BackgroundCheck
        include DfE::Wizard::Step

        attribute :has_dbs_check, :boolean

        validates :has_dbs_check, inclusion: [true, false]

        def self.permitted_params
          %i[has_dbs_check]
        end

        def requirements_met?
          DbsRequirements.new(wizard.registration, has_dbs_check: has_dbs_check).met?
        end
      end
    end
  end
end
