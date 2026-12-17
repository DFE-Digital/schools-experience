require 'rails_helper'

RSpec.describe 'Candidates::Registration steps', type: :request do
  include Candidates::SchoolHelper

  let(:school) { create(:bookings_school, :with_fixed_availability_preference) }
  let(:flexible_school) { create(:bookings_school) }

  before { allow(Feature).to receive(:enabled?).and_call_original }

  context 'when the registration wizard is switched off' do
    before { allow(Feature).to receive(:enabled?).with(:registration_wizard).and_return(false) }

    it 'is not found' do
      get registration_step_path(flexible_school, :personal_information)

      expect(response).to have_http_status(:not_found)
    end
  end

  context 'when the registration wizard is switched on' do
    include_context 'when the API candidate does not match back'

    before { allow(Feature).to receive(:enabled?).with(:registration_wizard).and_return(true) }

    it 'shows the first step for a flexible school' do
      get registration_step_path(flexible_school, :personal_information)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('First name')
    end

    it 'sends the candidate back to the first incomplete step' do
      get registration_step_path(flexible_school, :education)

      expect(response).to redirect_to(registration_step_path(flexible_school, :personal_information))
    end

    it 'saves a step, remembers the registration and moves on' do
      expect {
        patch registration_step_path(flexible_school, :personal_information),
          params: { personal_information: { first_name: 'Ada', last_name: 'Lovelace', email: 'ada@example.com' } }
      }.to change(Candidates::Registration, :count).by(1)

      expect(response).to redirect_to(registration_step_path(flexible_school, :contact_information))

      get registration_step_path(flexible_school, :contact_information)
      expect(response).to have_http_status(:ok)
    end

    it 'accepts a hyphen-separated step slug' do
      get registration_step_path(flexible_school, :personal_information)

      expect(response).to have_http_status(:ok)
    end

    it 're-renders with errors when the answers are invalid' do
      patch registration_step_path(flexible_school, :personal_information),
        params: { personal_information: { first_name: '' } }

      expect(response).to have_http_status(422)
      expect(response.body).to include('Enter your first name')
      expect(Candidates::Registration.count).to eq 0
    end

    it 'shows the session expired page for an expired registration' do
      patch registration_step_path(flexible_school, :personal_information),
        params: { personal_information: { first_name: 'Ada', last_name: 'Lovelace', email: 'ada@example.com' } }
      Candidates::Registration.update_all(expires_at: 1.minute.ago)

      get registration_step_path(flexible_school, :contact_information)

      expect(response.body).to include('Session expired')
    end

    it 'starts a new registration after the expired session page' do
      patch registration_step_path(flexible_school, :personal_information),
        params: { personal_information: { first_name: 'Ada', last_name: 'Lovelace', email: 'ada@example.com' } }
      Candidates::Registration.update_all(expires_at: 1.minute.ago)

      get registration_step_path(flexible_school, :contact_information)
      get registration_step_path(flexible_school, :personal_information)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('First name')
    end

    it 'keeps registrations for different schools apart' do
      patch registration_step_path(flexible_school, :personal_information),
        params: { personal_information: { first_name: 'Ada', last_name: 'Lovelace', email: 'ada@example.com' } }

      get registration_step_path(school, :personal_information)
      expect(response).to redirect_to(registration_step_path(school, :subject_and_date_information))
    end
  end

  describe 'step forms' do
  before do
    allow(Feature).to receive(:enabled?).and_call_original
    allow(Feature).to receive(:enabled?).with(:registration_wizard).and_return(true)
  end

  it 'renders every step of the journey' do
    school = create(:bookings_school)
    patch registration_step_path(school, :personal_information),
      params: { personal_information: { first_name: 'Ada', last_name: 'Lovelace', email: 'ada@example.com' } }
    Candidates::Registration.last.update!(
      building: '1 High St', postcode: 'M1 1AA', phone: '07765 432 100',
      degree_stage: 'Graduate or postgraduate', degree_subject: 'Maths',
      teaching_stage: 'It’s just an idea', subject_first_choice: Bookings::Subject.first.name,
      subject_second_choice: Candidates::Registration::Steps::TeachingPreference::NO_SECOND_SUBJECT,
      objectives: 'Learn', availability: 'Mondays', has_dbs_check: true
    )

    %i[personal_information contact_information education teaching_preference
       placement_preference availability_preference background_check].each do |step|
      get registration_step_path(school, step)
      expect(response).to have_http_status(:ok), "#{step} returned #{response.status}"
    end
  end
end
end
