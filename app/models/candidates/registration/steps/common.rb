module Candidates
  class Registration
    module Steps
      # Every step is a form object named after its step id, so form params arrive
      # as `personal_information[first_name]` and translations live under `personal_information`.
      module Common
        extend ActiveSupport::Concern

        included do
          include DfE::Wizard::Step

          def self.model_name
            ActiveModel::Name.new(self, nil, name.demodulize)
          end
        end
      end
    end
  end
end
