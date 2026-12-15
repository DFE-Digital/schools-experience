module Candidates
  class Registration
    module Steps
      class TeachingPreference
        include DfE::Wizard::Step

        OPTIONS = YAML.load_file(Rails.root.join('config/candidate_form_options.yml')).freeze
        NO_SECOND_SUBJECT = "I don't have a second subject".freeze

        attribute :teaching_stage, :string
        attribute :subject_first_choice, :string
        attribute :subject_second_choice, :string

        validates :teaching_stage, presence: true
        validates :teaching_stage, inclusion: { in: :available_teaching_stages }, if: -> { teaching_stage.present? }
        validates :subject_first_choice, presence: true
        validates :subject_first_choice, inclusion: { in: :available_subject_choices }, if: -> { subject_first_choice.present? }
        validates :subject_second_choice, presence: true
        validates :subject_second_choice, inclusion: { in: :second_subject_choices }, if: -> { subject_second_choice.present? }
        validate :second_choice_differs_from_first, if: -> { subject_second_choice.present? }

        def self.permitted_params
          %i[teaching_stage subject_first_choice subject_second_choice]
        end

        def available_teaching_stages
          OPTIONS.fetch('TEACHING_STAGES')
        end

        def available_subject_choices
          @available_subject_choices ||=
            if wizard.school.subjects.any?
              wizard.school.subjects.pluck(:name)
            else
              Candidates::School.subjects.map(&:last)
            end
        end

        def second_subject_choices
          [NO_SECOND_SUBJECT] + available_subject_choices
        end

      private

        def second_choice_differs_from_first
          return unless subject_second_choice == subject_first_choice

          errors.add :subject_second_choice, 'Second choice must be different than first choice'
        end
      end
    end
  end
end
