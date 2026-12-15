module Candidates
  class Registration
    module Steps
      class AvailabilityPreference
        include DfE::Wizard::Step

        attribute :availability, :string

        validates :availability, presence: true
        validates :availability, number_of_words: { less_than: 150 }, if: -> { availability.present? }

        def self.permitted_params
          %i[availability]
        end
      end
    end
  end
end
