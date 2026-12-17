require 'rails_helper'

RSpec.describe 'Candidates::Registration preview and confirmation', type: :request do
  include Candidates::SchoolHelper

  include ActiveJob::TestHelper
  include_context 'when the API candidate does not match back'

  let(:school) { create(:bookings_school) }
  let(:registration) do
    school.subjects << (Bookings::Subject.find_by(name: 'Maths') || create(:bookings_subject, name: 'Maths'))

    # Going through the first step hands the browser its registration cookie.
    patch registration_step_path(school, :personal_information),
      params: { personal_information: { first_name: 'Ada', last_name: 'Lovelace', email: 'ada@example.com' } }

    Candidates::Registration.last.tap { |r| r.update!(
      building: '1 High Street', town_or_city: 'Manchester', postcode: 'M1 1AA', phone: '07765 432 100',
      degree_stage: 'Graduate or postgraduate', degree_subject: 'Maths',
      teaching_stage: Candidates::Registration::Steps::TeachingPreference::OPTIONS.fetch('TEACHING_STAGES').first,
      subject_first_choice: 'Maths', subject_second_choice: Candidates::Registration::Steps::TeachingPreference::NO_SECOND_SUBJECT,
      objectives: 'Learn how to teach', availability: 'Any Monday', has_dbs_check: true) }
  end

  before do
    allow(Feature).to receive(:enabled?).and_call_original
    allow(Feature).to receive(:enabled?).with(:registration_wizard).and_return(true)
    registration
  end

  describe 'the preview' do
    it 'shows every answer with a change link back to the step' do
      get candidates_school_registration_preview_path(school)

      expect(response.body).to include('Ada Lovelace', '1 High Street, Manchester, M1 1AA', 'Learn how to teach', 'Any Monday')
      expect(response.body).to include(registration_step_path(school, :education, change: true).split('?').first)
    end

    it 'sends an unfinished registration to its first incomplete step' do
      registration.update!(objectives: nil)
      get candidates_school_registration_preview_path(school)

      expect(response).to redirect_to(registration_step_path(school, :placement_preference))
    end
  end

  describe 'saving a changed answer' do
    it 'returns to the preview' do
      patch registration_step_path(school, :placement_preference, change: true),
        params: { placement_preference: { objectives: 'Something new' } }

      expect(response).to redirect_to(candidates_school_registration_preview_path(school))
    end

    describe 'DBS requirements' do
      it 'shows the unmet-requirements outcome instead of progressing' do
        patch registration_step_path(school, :background_check),
          params: { background_check: { has_dbs_check: 'false' } }

        expect(response).to render_template('candidates/registration/steps/unmet_requirements')
        expect(response.body).to include('You need a DBS certificate at this school')
        expect(Bookings::PlacementRequest.count).to eq 0
      end
    end
  end

  describe 'confirming by email' do
    it 'sends a confirmation link and asks the candidate to check their inbox' do
      expect {
        post candidates_school_registration_confirmation_path(school)
      }.to have_enqueued_job(Candidates::Registration::SendConfirmationJob)

      expect(response).to redirect_to(candidates_school_registration_confirmation_path(school))
    end

    it 'can send the link again' do
      expect {
        post candidates_school_registration_confirmation_resend_path(school)
      }.to have_enqueued_job(Candidates::Registration::SendConfirmationJob)
    end

    it 'skips the email when the feature says so' do
      allow(Feature).to receive(:enabled?).with(:skip_candidate_confirmation_emails).and_return(true)

      expect { post candidates_school_registration_confirmation_path(school) }
        .to change(Bookings::PlacementRequest, :count).by(1)

      expect(response).to redirect_to(candidates_school_registration_completion_path(school))
    end
  end

  describe 'the emailed link' do
    let(:token) { registration.generate_token_for(:email_confirmation) }

    def visit_link(token)
      get candidates_school_registration_confirmation_link_path(school, token: token)
    end

    it 'completes the registration from any browser, without leaking the token' do
      expect { visit_link(token) }.to change(Bookings::PlacementRequest, :count).by(1)

      expect(response).to redirect_to(candidates_school_registration_completion_path(school))
      expect(response.headers['Referrer-Policy']).to eq 'no-referrer'
      expect(registration.reload.email_confirmed_at).to be_present
    end

    it 'is safe to follow twice' do
      visit_link(token)

      expect { visit_link(token) }.not_to change(Bookings::PlacementRequest, :count)
    end

    it 'treats a tampered token as an expired session' do
      visit_link('nonsense')

      expect(response.body).to include('Session expired')
    end

    it 'treats an expired registration as an expired session' do
      token
      registration.update_column(:expires_at, 1.hour.ago)

      visit_link(token)

      expect(response.body).to include('Session expired')
    end
  end
end
