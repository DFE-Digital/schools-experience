module Candidates
  class Registration
    module Steps
      class PersonalInformation
        include DfE::Wizard::Step

        attribute :first_name, :string
        attribute :last_name, :string
        attribute :email, :string

        validates :first_name, :last_name, presence: true, length: { maximum: 50 }, unless: :read_only?
        validates :email, presence: true, length: { maximum: 100 }
        validates :email, email_format: true, if: -> { email.present? }

        def self.permitted_params
          %i[first_name last_name email]
        end

        def email=(value)
          super(value&.strip)
        end

        # Names are locked once they come from the candidate's Gitis record.
        def read_only?
          wizard&.registration&.read_only?
        end

        def full_name
          [first_name, last_name].compact_blank.join(' ').presence
        end
      end
    end
  end
end
