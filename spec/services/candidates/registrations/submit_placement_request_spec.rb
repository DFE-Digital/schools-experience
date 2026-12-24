require 'rails_helper'

describe Candidates::Registrations::SubmitPlacementRequest do
  subject(:service) do
    described_class.new(registration_session, contact: nil, cancellation_url: cancellation_url, placement_url: placement_url)
  end

  include_context 'with a stubbed candidate school'
  include_context "when the API returns the latest privacy policy"
  include_context "when the API returns teaching subjects"

  let(:registration_session) { FactoryBot.build :registration_session, urn: school.urn }
  let(:school_experience) { instance_double(Bookings::Gitis::SchoolExperience, write_to_gitis_contact: true) }
  let(:cancellation_url) { ->(placement_request) { "cancel/#{placement_request.token}" } }
  let(:placement_url) { ->(placement_request) { "placement/#{placement_request.id}" } }


  before do
    allow(Candidates::Registrations::PlacementRequestJob).to receive(:perform_later)
    allow(Bookings::Gitis::SchoolExperience).to receive(:from_placement_request) { school_experience }
  end

  describe '#call' do
    let!(:candidate) { service.call }
    let(:placement_request) { Bookings::PlacementRequest.last }

    it 'returns the candidate who owns the new placement request' do
      expect(candidate).to be_a(Bookings::Candidate)
      expect(placement_request.candidate).to eq(candidate)
    end

    it 'writes the school experience to the API for the candidate' do
      expect(Bookings::Gitis::SchoolExperience).to have_received(:from_placement_request).with(placement_request, :requested)
      expect(school_experience).to have_received(:write_to_gitis_contact).with(candidate.gitis_uuid)
    end

    it 'stores the registration as completed' do
      stored = Candidates::Registrations::RegistrationStore.instance.retrieve!(registration_session.uuid)
      expect(stored).to be_completed
    end

    it 'enqueues the job with URLs built from the placement request' do
      expect(Candidates::Registrations::PlacementRequestJob).to have_received(:perform_later).with(
        registration_session.uuid,
        "cancel/#{placement_request.token}",
        "placement/#{placement_request.id}"
      )
    end
  end
end
