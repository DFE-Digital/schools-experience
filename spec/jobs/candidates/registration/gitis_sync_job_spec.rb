require 'rails_helper'

RSpec.describe Candidates::Registration::GitisSyncJob do
  include ActiveJob::TestHelper

  let(:placement_request) { create(:placement_request) }
  let(:registration) do
    create(:candidate_registration, school: placement_request.school, placement_request: placement_request,
      completed_at: Time.current)
  end
  let(:experience) { instance_double(Bookings::Gitis::SchoolExperience, write_to_gitis_contact: true) }

  before do
    allow(Bookings::Gitis::SchoolExperience).to receive(:from_placement_request).and_return(experience)
  end

  it 'writes the school experience to Gitis, then hands over to notification' do
    expect { described_class.perform_now(registration.id, host: 'example.com') }
      .to have_enqueued_job(Candidates::Registration::NotifyJob).with(registration.id, host: 'example.com')

    expect(experience).to have_received(:write_to_gitis_contact).with(placement_request.candidate.gitis_uuid)
  end

  it 'does not notify when Gitis fails, so the retry starts again' do
    allow(experience).to receive(:write_to_gitis_contact).and_raise(GetIntoTeachingApiClient::ApiError)

    described_class.perform_now(registration.id, host: 'example.com')

    expect(Candidates::Registration::NotifyJob).not_to have_been_enqueued
    expect(described_class).to have_been_enqueued.with(registration.id, host: 'example.com')
  end

  it 'is a no-op once the registration has gone' do
    registration.destroy!

    described_class.perform_now(registration.id, host: 'example.com')

    expect(experience).not_to have_received(:write_to_gitis_contact)
  end
end
