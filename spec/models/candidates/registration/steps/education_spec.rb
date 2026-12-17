require 'rails_helper'

RSpec.describe Candidates::Registration::Steps::Education do
  let(:stage) { described_class::OPTIONS.fetch('DEGREE_STAGES').first }

  it 'requires a degree stage from the list' do
    step = described_class.new
    expect(step).not_to be_valid
    step.degree_stage = 'Wizard school'
    step.validate
    expect(step.errors[:degree_stage]).to be_present
  end

  it 'requires a subject for a degree stage' do
    step = described_class.new(degree_stage: stage)
    expect(step).not_to be_valid
    expect(step.errors[:degree_subject]).to be_present
    expect(described_class.new(degree_stage: stage, degree_subject: 'Physics')).to be_valid
  end

  it 'does not accept a subject when there is no degree' do
    step = described_class.new(degree_stage: described_class::NO_DEGREE, degree_subject: 'Physics')
    expect(step).not_to be_valid
    expect(described_class.new(degree_stage: described_class::NO_DEGREE)).to be_valid
  end

  it 'requires an explanation for Other and drops it otherwise' do
    other = described_class.new(degree_stage: 'Other', degree_subject: 'Physics')
    expect(other).not_to be_valid
    expect(other.errors[:degree_stage_explaination]).to be_present

    step = described_class.new(degree_stage: stage, degree_subject: 'Physics', degree_stage_explaination: 'x')
    expect(step.degree_stage_explaination).to be_nil
  end

  it 'takes the subject from the no-javascript field when nojs is posted' do
    step = described_class.new(degree_stage: stage, nojs: 'true', degree_subject_nojs: 'Maths')
    expect(step.degree_subject).to eq 'Maths'
  end

  it 'populates the no-javascript field from the saved subject' do
    expect(described_class.new(degree_stage: stage, degree_subject: 'Maths').degree_subject_nojs).to eq 'Maths'
  end

  it 'takes the subject from the autocomplete field when present' do
    step = described_class.new(degree_stage: stage, degree_subject_raw: 'Chemistry')
    expect(step.degree_subject).to eq 'Chemistry'
  end
end
