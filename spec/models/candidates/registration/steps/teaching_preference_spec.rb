require 'rails_helper'

RSpec.describe Candidates::Registration::Steps::TeachingPreference do
  let(:school) { create(:bookings_school) }
  let(:wizard) { Struct.new(:school).new(school) }
  let(:stage) { described_class::OPTIONS.fetch('TEACHING_STAGES').first }
  let(:subjects) { create_list(:bookings_subject, 2) }

  before { school.subjects << subjects }

  def step_for(**attrs)
    described_class.new(**attrs).tap { |step| step.wizard = wizard }
  end

  it 'is valid with a stage and two different subjects the school offers' do
    expect(step_for(teaching_stage: stage, subject_first_choice: subjects.first.name, subject_second_choice: subjects.last.name)).to be_valid
  end

  it 'allows no second subject' do
    expect(step_for(teaching_stage: stage, subject_first_choice: subjects.first.name, subject_second_choice: described_class::NO_SECOND_SUBJECT)).to be_valid
  end

  it 'requires all fields' do
    step = step_for
    step.validate
    expect(step.errors.attribute_names).to contain_exactly(:teaching_stage, :subject_first_choice, :subject_second_choice)
  end

  it 'rejects the same subject twice' do
    step = step_for(teaching_stage: stage, subject_first_choice: subjects.first.name, subject_second_choice: subjects.first.name)
    expect(step).not_to be_valid
  end

  it 'rejects subjects the school does not offer' do
    step = step_for(teaching_stage: stage, subject_first_choice: 'Underwater basket weaving', subject_second_choice: subjects.first.name)
    expect(step).not_to be_valid
  end
end
