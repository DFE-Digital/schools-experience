require 'rails_helper'

RSpec.describe Candidates::Registration::Preview do
  subject(:preview) { described_class.new(registration) }

  let(:registration) do
    build(:candidate_registration, first_name: 'Ada', last_name: 'Lovelace', building: '1 High Street',
      street: '', town_or_city: 'Manchester', postcode: 'M1 1AA', degree_stage: 'Other',
      degree_stage_explaination: 'Self taught', has_dbs_check: false, availability: 'Any Monday')
  end

  it 'joins the name and the non-blank address lines' do
    expect(preview.full_name).to eq 'Ada Lovelace'
    expect(preview.full_address).to eq '1 High Street, Manchester, M1 1AA'
  end

  it 'describes the degree stage and the DBS answer' do
    expect(preview).to have_attributes(degree_stage: 'Other - Self taught', dbs_check_document: 'No')
  end

  it 'provides the attributes required by the candidate confirmation email' do
    expect(preview).to have_attributes(
      teaching_subject_first_choice: registration.subject_first_choice,
      teaching_subject_second_choice: registration.subject_second_choice,
      placement_outcome: registration.objectives
    )
  end

  it 'describes availability by the free text for flexible schools' do
    expect(preview.placement_availability_description).to eq 'Any Monday'
  end
end
