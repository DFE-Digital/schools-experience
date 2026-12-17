require 'rails_helper'

RSpec.describe 'Candidates::Registration sign in', type: :request do
  include Candidates::SchoolHelper

  let(:school) { create(:bookings_school) }
  let(:personal_information) { { first_name: 'Matthew', last_name: 'Richards', email: 'first@thisaddress.com' } }

  before do
    allow(Feature).to receive(:enabled?).and_call_original
    allow(Feature).to receive(:enabled?).with(:registration_wizard).and_return(true)
  end

  def submit_personal_information
    patch registration_step_path(school, :personal_information),
      params: { personal_information: personal_information }
  end

  context 'when the API candidate does not match back' do
    include_context 'when the API candidate does not match back'

    it 'carries on to contact information' do
      submit_personal_information

      expect(response).to redirect_to(registration_step_path(school, :contact_information))
    end
  end

  context 'when the API candidate matches back' do
    include_context 'when the API candidate matches back'

    it 'asks the candidate to verify their email' do
      submit_personal_information

      expect(response).to redirect_to(candidates_school_registration_sign_in_path(school))
      follow_redirect!
      expect(response.body).to include('first@thisaddress.com')
    end

    context 'with a correct verification code' do
      include_context 'when the API returns a correct verification code'

      let(:sign_up) do
        build(:api_schools_experience_sign_up_with_name, first_name: 'Matthew', last_name: 'Richards',
          email: 'first@thisaddress.com', telephone: '07765 432 100', address_line1: '1 High Street')
      end

      before do
        submit_personal_information
        put candidates_school_registration_sign_in_path(school), params: {
          candidates_verification_code: personal_information.slice(:email).merge(firstname: 'Matthew', lastname: 'Richards', code: code)
        }
      end

      it 'signs the candidate in and prefills the registration from their record' do
        expect(response).to redirect_to(registration_step_path(school, :contact_information))
        expect(Candidates::Registration.last).to have_attributes(
          read_only: true, phone: '07765 432 100', building: '1 High Street', gitis_contact_id: sign_up.candidate_id
        )
        expect(Candidates::Registration.last.email_confirmed_at).to be_present
      end

      it 'does not ask for verification again' do
        patch registration_step_path(school, :personal_information),
          params: { personal_information: { first_name: 'Eve' } }

        expect(response).to redirect_to(registration_step_path(school, :contact_information))
        expect(Candidates::Registration.last.first_name).to eq 'Matthew'
      end
    end

    context 'with an incorrect verification code' do
      include_context 'when the API returns an incorrect verification code'

      it 'asks again' do
        submit_personal_information
        put candidates_school_registration_sign_in_path(school), params: {
          candidates_verification_code: { email: 'first@thisaddress.com', firstname: 'Matthew', lastname: 'Richards', code: '000000' }
        }

        expect(response).to have_http_status(422)
      end
    end
  end

  context 'when a candidate repeatedly submits an incorrect verification code' do
    include_context 'when the API candidate matches back'
    include_context 'when the API returns an incorrect verification code'

    it 'limits attempts by the registration email even if the submitted email changes' do
      submit_personal_information

      5.times do |attempt|
        put candidates_school_registration_sign_in_path(school), params: {
          candidates_verification_code: { code: '000000', email: "other-#{attempt}@example.com" }
        }
      end

      put candidates_school_registration_sign_in_path(school), params: {
        candidates_verification_code: { code: '000000', email: 'another@example.com' }
      }

      expect(response).to have_http_status(:too_many_requests)
    end
  end

  it 'sends a candidate with no personal information back to the start' do
    get candidates_school_registration_sign_in_path(school)

    expect(response).to redirect_to(registration_step_path(school, :personal_information))
  end

  it 'does not accept PATCH for verification code exchange' do
    expect {
      patch candidates_school_registration_sign_in_path(school),
        params: { candidates_verification_code: { code: '000000' } }
    }.to raise_error(ActionController::RoutingError)
  end
end
