require 'rails_helper'

RSpec.describe 'Candidates::Registration journey', type: :request do
  include Candidates::SchoolHelper

  include ActiveJob::TestHelper
  include_context 'when the API candidate does not match back'

  let(:school) { create(:bookings_school, :with_subjects) }
  let(:stages) { Candidates::Registration::Steps::TeachingPreference::OPTIONS.fetch('TEACHING_STAGES') }
  let(:subject_name) { school.subjects.first.name }

  let(:answers) do
    {
      personal_information: { first_name: 'Ada', last_name: 'Lovelace', email: 'ada@example.com' },
      contact_information: { building: '1 High Street', town_or_city: 'Manchester', postcode: 'M1 1AA', phone: '07765 432 100' },
      education: { degree_stage: 'Graduate or postgraduate', degree_subject: 'Maths' },
      teaching_preference: { teaching_stage: stages.first, subject_first_choice: subject_name,
                             subject_second_choice: Candidates::Registration::Steps::TeachingPreference::NO_SECOND_SUBJECT },
      placement_preference: { objectives: 'Learn how to teach' },
      availability_preference: { availability: 'Any Monday' },
      background_check: { has_dbs_check: 'true' }
    }
  end

  before do
    allow(Feature).to receive(:enabled?).and_call_original
    allow(Feature).to receive(:enabled?).with(:registration_wizard).and_return(true)
  end

  it 'takes a candidate from the first step to a placement request' do
    step = :personal_information
    while answers.key?(step)
      patch registration_step_path(school, step), params: { step => answers.fetch(step) }
      expect(response).to have_http_status(:redirect), "#{step} did not save"
      break if response.location.include?('/registration/preview')

      step = response.location[%r{/registration/([\w-]+)\z}, 1].tr("-", "_").to_sym
    end

    get candidates_school_registration_preview_path(school)
    expect(response.body).to include('Ada Lovelace')

    post candidates_school_registration_confirmation_path(school)
    token = Candidates::Registration.last.generate_token_for(:email_confirmation)

    expect { get candidates_school_registration_confirmation_link_path(school, token: token) }
      .to change(Bookings::PlacementRequest, :count).by(1)
      .and have_enqueued_job(Candidates::Registration::GitisSyncJob)
    expect(response).to redirect_to(candidates_school_registration_completion_path(school))
  end
end
