module Candidates
  class Registration
    class Wizard
      include DfE::Wizard

      delegate :school, to: :registration

      def initialize(registration:, current_step: nil, current_step_params: {})
        state_store = StateStore.new(repository: Repository.new(record: registration))

        super(state_store: state_store, current_step: current_step, current_step_params: current_step_params)
      end

      def registration
        state_store.repository.record
      end

      def steps_processor
        @steps_processor ||= DfE::Wizard::StepsProcessor::Graph.draw(self, predicate_caller: state_store) do |graph|
          graph.add_node :subject_and_date_information, Steps::SubjectAndDateInformation
          graph.add_node :personal_information, Steps::PersonalInformation
          graph.add_node :contact_information, Steps::ContactInformation
          graph.add_node :education, Steps::Education
          graph.add_node :teaching_preference, Steps::TeachingPreference
          graph.add_node :placement_preference, Steps::PlacementPreference
          graph.add_node :availability_preference, Steps::AvailabilityPreference
          graph.add_node :background_check, Steps::BackgroundCheck

          graph.conditional_root(potential_root: %i[subject_and_date_information personal_information]) do |state|
            state.fixed_dates? ? :subject_and_date_information : :personal_information
          end

          graph.add_edge from: :subject_and_date_information, to: :personal_information
          graph.add_edge from: :personal_information, to: :contact_information
          graph.add_edge from: :contact_information, to: :education
          graph.add_edge from: :education, to: :teaching_preference
          graph.add_edge from: :teaching_preference, to: :placement_preference
          graph.add_conditional_edge from: :placement_preference, when: :fixed_dates?,
            then: :background_check, else: :availability_preference
          graph.add_edge from: :availability_preference, to: :background_check
        end
      end

      def route_strategy
        DfE::Wizard::RouteStrategy::DynamicRoutes.new(
          state_store: state_store,
          path_builder: ->(step_id, _state_store, url_helpers, options) {
            url_helpers.candidates_school_registration_step_path(
              school_id: school.urn, step: step_id.to_s.tr("_", "-"), **options
            )
          }
        )
      end

      # Names and email are locked once they come from Gitis.
      def permitted_params
        params = super
        registration.read_only? && current_step_name == :personal_information ? [] : params
      end

      def first_incomplete_step_path
        incomplete_step = full_flow.find { |step_id| !valid?(step_id) }
        incomplete_step ||= :background_check unless requirements_met?
        route_strategy.resolve(step_id: incomplete_step || root_step)
      end

      def complete?
        full_flow.all? { |step_id| valid?(step_id) } && requirements_met?
      end

      def requirements_met?
        DbsRequirements.new(registration).met?
      end

    private

      def full_flow
        flow_path(:background_check)
      end
    end
  end
end
