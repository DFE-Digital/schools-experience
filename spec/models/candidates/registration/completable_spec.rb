require 'rails_helper'

RSpec.describe Candidates::Registration::Completable do
  include ActiveJob::TestHelper
  include_context 'when the API candidate does not match back'

  let(:school) { create(:bookings_school) }
  let(:subject_one) { Bookings::Subject.find_by(name: 'Maths') || create(:bookings_subject, name: 'Maths') }
  let(:subject_two) { Bookings::Subject.find_by(name: 'Physics') || create(:bookings_subject, name: 'Physics') }
  let(:registration) do
    school.subjects << subject_one << subject_two

    create(:candidate_registration,
      school: school, first_name: 'Ada', last_name: 'Lovelace', email: 'ada@example.com',
      building: '1 High Street', town_or_city: 'Manchester', postcode: 'M1 1AA', phone: '07765 432 100',
      degree_stage: 'Graduate or postgraduate', degree_subject: 'Maths',
      teaching_stage: Candidates::Registration::Steps::TeachingPreference::OPTIONS.fetch('TEACHING_STAGES').first,
      subject_first_choice: 'Maths', subject_second_choice: 'Physics',
      objectives: 'Learn how to teach', availability: 'Any Monday', has_dbs_check: true)
  end
  let(:api) { instance_double(GetIntoTeachingApiClient::SchoolsExperienceApi) }
  let(:privacy_api) { instance_double(GetIntoTeachingApiClient::PrivacyPoliciesApi) }

  before do
    allow(GetIntoTeachingApiClient::SchoolsExperienceApi).to receive(:new).and_return(api)
    allow(GetIntoTeachingApiClient::PrivacyPoliciesApi).to receive(:new).and_return(privacy_api)
    allow(privacy_api).to receive(:get_latest_privacy_policy).and_return(double(id: 'policy'))
    allow(api).to receive(:sign_up_schools_experience_candidate) do |contact|
      contact.tap { |c| c.candidate_id = SecureRandom.uuid }
    end
    allow(Bookings::Gitis::SubjectFetcher).to receive(:api_subject_id_from_gitis_value)
  end

  describe '#complete' do
    it 'creates one placement request from the answers' do
      request = registration.complete(host: 'example.com')

      expect(request).to have_attributes(
        school: school, objectives: 'Learn how to teach', availability: 'Any Monday',
        subject_first_choice: 'Maths', has_dbs_check: true
      )
      expect(registration.reload).to have_attributes(completed_at: be_present, placement_request: request)
    end

    it 'enqueues the Gitis sync once, however many times it is completed' do
      expect {
        2.times { registration.complete(host: 'example.com') }
      }.to change(Bookings::PlacementRequest, :count).by(1)
        .and have_enqueued_job(Candidates::Registration::GitisSyncJob).once
    end

    it 'does not create a second request for a stale copy of the same registration' do
      stale = Candidates::Registration.find(registration.id)

      first = registration.complete(host: 'example.com')

      expect(stale.complete(host: 'example.com')).to eq first
      expect(Bookings::PlacementRequest.count).to eq 1
    end

    it 'refuses an unfinished registration' do
      registration.update!(objectives: nil)

      expect { registration.complete(host: 'example.com') }.to raise_error(described_class::Incomplete)
      expect(Bookings::PlacementRequest.count).to eq 0
    end

    it 'refuses a registration that does not meet the school DBS requirements' do
      registration.update!(has_dbs_check: false)

      expect { registration.complete(host: 'example.com') }.to raise_error(described_class::Incomplete)
      expect(Bookings::PlacementRequest.count).to eq 0
    end
  end
end
