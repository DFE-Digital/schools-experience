module Candidates
  class Registration
    module Steps
      class Education
        include Common

        OPTIONS = YAML.load_file(Rails.root.join('config/candidate_form_options.yml')).freeze
        NO_DEGREE = "I don't have a degree and am not studying for one".freeze
        OTHER = 'Other'.freeze
        NO_DEGREE_SUBJECT = 'Not applicable'.freeze

        attribute :degree_stage, :string
        attribute :degree_stage_explaination, :string
        attribute :degree_subject, :string

        # The form posts the subject from the autocomplete, or from a plain text
        # field when JavaScript is unavailable.
        attr_accessor :degree_subject_raw, :degree_subject_nojs, :nojs

        validates :degree_stage, presence: true
        validates :degree_stage, inclusion: { in: :available_degree_stages }, if: -> { degree_stage.present? }
        validates :degree_stage_explaination, presence: true, if: :other?
        validates :degree_subject, presence: true, if: :requires_subject?
        validates :degree_subject, absence: true, unless: :requires_subject?

        def self.permitted_params
          %i[degree_stage degree_stage_explaination degree_subject degree_subject_raw degree_subject_nojs nojs]
        end

        def initialize(attributes = {})
          super
          self.degree_stage_explaination = nil unless other?
          self.degree_subject = degree_subject_raw if degree_subject_raw
          self.degree_subject = degree_subject_nojs if !degree_subject_raw && nojs?
          self.degree_subject_nojs = degree_subject
        end

        def available_degree_stages
          OPTIONS.fetch('DEGREE_STAGES')
        end

        def available_degree_subjects
          DfE::ReferenceData::Degrees::SUBJECTS.all
        end

        def requires_subject_for_degree_stage?(stage)
          stage != NO_DEGREE
        end

        def requires_explanation_for_degree_stage?(stage)
          stage == OTHER
        end

        def no_degree_subject
          NO_DEGREE_SUBJECT
        end

      private

        def other?
          requires_explanation_for_degree_stage?(degree_stage)
        end

        def requires_subject?
          requires_subject_for_degree_stage?(degree_stage)
        end

        def nojs?
          ActiveModel::Type::Boolean.new.cast(nojs)
        end
      end
    end
  end
end
