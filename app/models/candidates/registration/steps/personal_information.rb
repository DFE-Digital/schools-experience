module Candidates
  class Registration
    module Steps
      class PersonalInformation
        include DfE::Wizard::Step

        attribute :first_name, :string
        attribute :last_name, :string
        attribute :email, :string
        attribute :read_only, :boolean, default: false

        validates :first_name, :last_name, presence: true, length: { maximum: 50 }, unless: :read_only
        validates :email, presence: true, length: { maximum: 100 }
        validates :email, email_format: true, if: -> { email.present? }

        def self.permitted_params
          %i[first_name last_name email]
        end

        def email=(value)
          super(value&.strip)
        end

        def full_name
          [first_name, last_name].compact_blank.join(' ').presence
        end
      end
    end
  end
end
