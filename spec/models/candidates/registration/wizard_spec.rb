require 'rails_helper'

RSpec.describe Candidates::Registration::Wizard do
  subject(:wizard) { described_class.new(registration: registration, current_step: current_step) }

  let(:school) { create(:bookings_school, :with_fixed_availability_preference) }
  let(:flexible_school) { create(:bookings_school) }
  let(:registration) { create(:candidate_registration, school: school) }
  let(:current_step) { nil }

  describe 'the journey for a school with fixed dates' do
    it 'starts with the date and subject' do
      expect(wizard.root_step).to eq :subject_and_date_information
    end

    it 'goes through the steps in order, skipping availability' do
      expect(wizard.flow_path(:background_check)).to eq %i[
        subject_and_date_information personal_information contact_information education
        teaching_preference placement_preference background_check
      ]
    end
  end

  describe 'the journey for a school with flexible dates' do
    let(:school) { flexible_school }

    it 'starts with personal information and asks for availability after the placement preference' do
      expect(wizard.root_step).to eq :personal_information
      expect(wizard.flow_path(:background_check)).to eq %i[
        personal_information contact_information education teaching_preference
        placement_preference availability_preference background_check
      ]
    end
  end

  describe 'saving a step' do
    let(:school) { flexible_school }
    let(:current_step) { :personal_information }

    it 'writes the answers to the registration' do
      wizard = described_class.new(
        registration: registration, current_step: current_step,
        current_step_params: { personal_information: { first_name: 'Ada', last_name: 'Lovelace', email: 'ada@example.com' } }
      )

      expect(wizard.save_current_step).to be true
      expect(registration.reload).to have_attributes(first_name: 'Ada', last_name: 'Lovelace', email: 'ada@example.com')
      expect(wizard.next_step).to eq :contact_information
    end

    it 'does not save invalid answers' do
      wizard = described_class.new(registration: registration, current_step: current_step, current_step_params: { personal_information: { first_name: '' } })

      expect(wizard.save_current_step).to be false
      expect(registration.reload.first_name).to be_nil
    end

    it 'does not let locked names be overwritten' do
      registration.update!(first_name: 'Grace', last_name: 'Hopper', email: 'grace@example.com', read_only: true)
      wizard = described_class.new(
        registration: registration, current_step: current_step,
        current_step_params: ActionController::Parameters.new(personal_information: { first_name: "Eve", email: "eve@example.com" })
      )

      wizard.save_current_step
      expect(registration.reload.first_name).to eq 'Grace'
    end
  end

  describe '#valid_path_to?' do
    let(:school) { flexible_school }

    it 'only allows steps after every earlier step is valid' do
      expect(wizard.valid_path_to?(:personal_information)).to be true
      expect(wizard.valid_path_to?(:contact_information)).to be false

      registration.update!(first_name: 'Ada', last_name: 'Lovelace', email: 'ada@example.com')
      expect(described_class.new(registration: registration).valid_path_to?(:contact_information)).to be true
    end
  end
end
