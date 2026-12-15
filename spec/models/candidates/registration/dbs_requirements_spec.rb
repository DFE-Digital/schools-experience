require 'rails_helper'

RSpec.describe Candidates::Registration::DbsRequirements do
  subject(:requirements) { described_class.new(registration) }

  let(:profile) { instance_double(Bookings::Profile, dbs_policy_conditions: policy, dbs_fee_amount_pounds?: fee) }
  let(:school) { instance_double(Bookings::School, profile: profile, availability_preference_fixed: false, experience_type: experience_type) }
  let(:registration) { instance_double(Candidates::Registration, school: school, has_dbs_check: false, placement_date: nil) }
  let(:policy) { 'required' }
  let(:fee) { false }
  let(:experience_type) { 'inschool' }


  it { is_expected.not_to be_met }

  context 'when the candidate has a DBS check' do
    subject(:requirements) { described_class.new(registration, has_dbs_check: true) }

    it { is_expected.to be_met }
  end

  context 'when the school does not require one' do
    let(:policy) { 'notrequired' }

    it { is_expected.to be_met }
  end

  context 'when the school arranges and charges for the check' do
    let(:fee) { true }

    it { is_expected.to be_met }
  end

  context 'when only required in school' do
    let(:policy) { 'inschool' }

    it { is_expected.not_to be_met }

    context 'with a virtual experience' do
      let(:experience_type) { 'virtual' }

      it { is_expected.to be_met }
    end

    context 'with fixed dates' do
      let(:date) { instance_double(Bookings::PlacementDate, virtual: true) }

      before do
        allow(school).to receive(:availability_preference_fixed).and_return(true)
        allow(registration).to receive(:placement_date).and_return(date)
      end

      it { is_expected.to be_met }
    end
  end
end
