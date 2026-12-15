module Candidates
  class Registration
    module Steps
      class ContactInformation
        include DfE::Wizard::Step

        attribute :building, :string
        attribute :street, :string
        attribute :town_or_city, :string
        attribute :county, :string
        attribute :postcode, :string
        attribute :phone, :string

        validates :building, presence: true, length: { maximum: 250 }
        validates :street, length: { maximum: 250 }
        validates :town_or_city, length: { maximum: 80 }
        validates :county, length: { maximum: 50 }
        validates :postcode, presence: true, length: { maximum: 20 }
        validate :postcode_is_valid, if: -> { postcode.present? }
        validates :phone, presence: true, length: { maximum: 50 }
        validates :phone, phone: true, if: -> { phone.present? }

        def self.permitted_params
          %i[building street town_or_city county postcode phone]
        end

      private

        def postcode_is_valid
          errors.add :postcode, :invalid unless UKPostcode.parse(postcode).full_valid?
        end
      end
    end
  end
end
