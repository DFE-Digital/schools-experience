module Candidates
  class Registration
    module Steps
      class PlacementPreference
        include DfE::Wizard::Step

        attribute :objectives, :string

        validates :objectives, presence: true
        validates :objectives, number_of_words: { less_than: 150 }, if: -> { objectives.present? }

        def self.permitted_params
          %i[objectives]
        end
      end
    end
  end
end
