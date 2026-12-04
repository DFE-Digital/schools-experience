require 'rails_helper'

describe Candidates::Registrations::PlacementRequestConfirmationsController, type: :request do
  include_context 'with a stubbed candidate school'
  include_context "when the API returns the latest privacy policy"
  include_context "when the API returns teaching subjects"

  let :registration_session do
    FactoryBot.build :registration_session, urn: school.urn
  end

  let :uuid do
    registration_session.uuid
  end

  let :school_experience do
    instance_double(Bookings::Gitis::SchoolExperience)
  end

  before do
    Candidates::Registrations::RegistrationStore.instance.store! \
      registration_session

    allow(Candidates::Registrations::PlacementRequestJob).to \
      receive(:perform_later).and_return(true)

    allow(Bookings::Gitis::SchoolExperience).to \
      receive(:from_placement_request) { school_experience }

    allow(school_experience).to \
      receive(:write_to_gitis_contact)
  end

  describe '#show' do
    shared_examples 'a read-only confirmation page' do
      it 'asks for confirmation without submitting the request or signing in' do
        expect { get confirmation_path }.not_to change(Bookings::PlacementRequest, :count)

        page = Capybara.string(response.body)
        expect(page).to have_css('h1', text: 'Confirm your school experience request')
        expect(page).to have_text(school.name)
        expect(page).to have_css("form[action='#{candidates_registrations_placement_request_path(uuid)}'][method='post']")
        expect(page).to have_button('Confirm and send request')
        expect(page).to have_link('Do not send this request', href: candidates_root_path)
        expect(Bookings::Candidate.count).to eq(0)
        expect(session['gitis_contact']).to be_nil
        expect(Candidates::Registrations::RegistrationStore.instance.retrieve!(uuid)).not_to be_completed
        expect(Candidates::Registrations::PlacementRequestJob).not_to have_received(:perform_later)
        expect(school_experience).not_to have_received(:write_to_gitis_contact)
      end
    end

    context 'with the link in new emails' do
      let(:confirmation_path) { "/candidates/registrations/placement_requests/#{uuid}" }

      it_behaves_like 'a read-only confirmation page'
    end

    context 'with an existing email link' do
      let(:confirmation_path) { "/candidates/confirm/#{uuid}" }

      it_behaves_like 'a read-only confirmation page'
    end

    it 'renders the expired page for a missing registration' do
      get '/candidates/confirm/bad-uuid'

      expect(response).to render_template('candidates/registrations/placement_requests/session_expired')
    end

    it 'redirects an already completed registration without sending it again' do
      registration_session.flag_as_completed!
      Candidates::Registrations::RegistrationStore.instance.store!(registration_session)

      get "/candidates/confirm/#{uuid}"

      expect(response).to redirect_to(candidates_school_registrations_placement_request_path(school, uuid: uuid))
      expect(Candidates::Registrations::PlacementRequestJob).not_to have_received(:perform_later)
    end
  end
end
