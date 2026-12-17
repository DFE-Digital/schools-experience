require 'rails_helper'

RSpec.describe Candidates::Registration::Steps::SubjectAndDateInformation do
  let(:school) { create(:bookings_school, :with_fixed_availability_preference) }
  let(:wizard) { Struct.new(:school).new(school) }

  def step_for(**attrs)
    described_class.new(**attrs).tap { |step| step.wizard = wizard }
  end

  it 'requires a date' do
    expect(step_for).not_to be_valid
  end

  it 'reports whether primary and secondary dates are available' do
    expect(step_for).not_to have_primary_dates
    expect(step_for).not_to have_secondary_dates
    expect(step_for).not_to have_primary_and_secondary_dates

    create(:bookings_placement_date, :not_supporting_subjects, bookings_school: school)
    step = step_for
    expect(step).to have_primary_dates
    expect(step).not_to have_secondary_dates
    expect(step).not_to have_primary_and_secondary_dates
  end

  it 'is valid with a date that is not subject specific' do
    date = create(:bookings_placement_date, bookings_school: school)
    expect(step_for(bookings_placement_date_id: date.id)).to be_valid
  end

  it "rejects another school's date" do
    other = create(:bookings_placement_date, bookings_school: create(:bookings_school))
    expect(step_for(bookings_placement_date_id: other.id)).not_to be_valid
  end

  it 'requires a subject for a subject specific date' do
    maths = Bookings::Subject.find_by!(name: 'Maths')
    school.subjects << maths
    date = build(:bookings_placement_date, :subject_specific, bookings_school: school)
    date.subjects << maths
    date.save!
    step = step_for(bookings_placement_date_id: date.id)
    expect(step).not_to be_valid
    expect(step.errors[:bookings_subject_id]).to be_present
  end

  it 'splits a combined date and subject value' do
    step = step_for(date_and_subject_ids: '3_4')
    expect([step.bookings_placement_date_id, step.bookings_subject_id]).to eq [3, 4]
  end
end
