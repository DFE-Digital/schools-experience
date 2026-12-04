require 'rails_helper'

describe Candidates::Registrations::PlacementRequestsController, type: :request do
  include_context 'with a stubbed candidate school'
  include_context "when the API returns the latest privacy policy"
  include_context "when the API returns teaching subjects"

  let :registration_session do
    FactoryBot.build :registration_session, urn: school.urn
  end

  let :uuid do
    registration_session.uuid
  end

  let(:placement_request_count) { Bookings::PlacementRequest.count }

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

  describe '#confirm' do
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

      expect(response).to render_template(:session_expired)
    end

    it 'redirects an already completed registration without sending it again' do
      registration_session.flag_as_completed!
      Candidates::Registrations::RegistrationStore.instance.store!(registration_session)

      get "/candidates/confirm/#{uuid}"

      expect(response).to redirect_to(candidates_school_registrations_placement_request_path(school, uuid: uuid))
      expect(Candidates::Registrations::PlacementRequestJob).not_to have_received(:perform_later)
    end
  end

  describe '#create' do
    before do
      @placement_request_count = Bookings::PlacementRequest.count
    end

    it 'reads the completion state after acquiring the registration lock' do
      store = Candidates::Registrations::RegistrationStore.instance
      allow(store).to receive(:with_lock).with(uuid).and_wrap_original do |original, key, &block|
        registration_session.flag_as_completed!
        store.store!(registration_session)
        original.call(key, &block)
      end

      expect {
        post "/candidates/registrations/placement_requests/#{uuid}"
      }.not_to change(Bookings::PlacementRequest, :count)

      expect(Candidates::Registrations::PlacementRequestJob).not_to have_received(:perform_later)
    end

    context 'when uuid not found' do
      before do
        placement_request_count
        post "/candidates/registrations/placement_requests/bad-uuid"
      end

      it "doesn't create a new PlacementRequest" do
        expect(Bookings::PlacementRequest.count).to \
          eq placement_request_count
      end

      it "doesn't queue a PlacementRequestJob" do
        expect(Candidates::Registrations::PlacementRequestJob).not_to \
          have_received :perform_later
      end

      it 'renders the session expired view' do
        expect(response).to render_template :session_expired
      end
    end

    context 'when uuid found' do
      context 'when registration job already enqueued' do
        before do
          post "/candidates/registrations/placement_requests/#{uuid}"
          placement_request_count
          post "/candidates/registrations/placement_requests/#{uuid}"
        end

        it "doesn't create a new PlacementRequest" do
          expect(Bookings::PlacementRequest.count).to \
            eq placement_request_count
        end

        it "doesn't requeue a PlacementRequestJob" do
          expect(Candidates::Registrations::PlacementRequestJob).to \
            have_received(:perform_later).exactly(:once)
        end

        it 'redirects to placement request show' do
          expect(response).to redirect_to \
            candidates_school_registrations_placement_request_path(
              school,
                                                        uuid: uuid
            )
        end
      end

      context 'when registration job not already enqueued' do
        shared_examples 'a successful create' do
          before do
            placement_request_count
            post "/candidates/registrations/placement_requests/#{uuid}"
          end

          let :stored_registration_session do
            Candidates::Registrations::RegistrationStore.instance.retrieve! uuid
          end

          it 'marks the registration as completed and re-stores it in redis' do
            expect(stored_registration_session).to be_completed
          end

          it "creates a candidate" do
            expect(Bookings::Candidate.count).to eq(1)
          end

          it "assigns contact attrs" do
            expect(session['gitis_contact']).to include \
              firstName: stored_registration_session.personal_information.first_name,
              lastName: stored_registration_session.personal_information.last_name
          end

          it 'creates a bookings placement request' do
            expect(Bookings::PlacementRequest.count).to \
              eq placement_request_count + 1
            expect(Bookings::PlacementRequest.last.school).to \
              eq stored_registration_session.school
          end

          it 'enqueues the placement request job' do
            expect(Candidates::Registrations::PlacementRequestJob).to \
              have_received(:perform_later).with \
                uuid,
                candidates_cancel_url(Bookings::PlacementRequest.last.token),
                schools_placement_request_url(Bookings::PlacementRequest.last)
          end

          it 'creates a school experience and sends it to the API' do
            created = Bookings::Candidate.last

            expect(Bookings::Gitis::SchoolExperience).to \
              have_received(:from_placement_request).with(instance_of(Bookings::PlacementRequest), :requested)
            expect(school_experience).to \
              have_received(:write_to_gitis_contact).with(created.gitis_uuid)
          end

          it 'redirects to placement request show' do
            expect(response).to redirect_to \
              candidates_school_registrations_placement_request_path(
                school,
                uuid: uuid
              )
          end
        end

        context 'when school has changed availability type' do
          let :registration_session do
            FactoryBot.build :registration_session, :with_placement_date, urn: school.urn
          end

          before do
            school.update! availability_preference_fixed: true
          end

          it_behaves_like 'a successful create'
        end

        context 'when school has not changed availability type' do
          it_behaves_like 'a successful create'
        end

        context 'with an invalid session' do
          let :incomplete_registration_session do
            FactoryBot.build :registration_session,
                             urn: '333333', uuid: 'aaa', with: [:personal_information]
          end

          before do
            Candidates::Registrations::RegistrationStore.instance.store! \
              incomplete_registration_session

            post "/candidates/registrations/placement_requests/#{incomplete_registration_session.uuid}"
          end

          it 'redirects to the first missing step' do
            expect(response).to redirect_to \
              "/candidates/schools/#{incomplete_registration_session.urn}/registrations/contact_information/new"
          end
        end
      end
    end
  end

  describe '#show' do
    before do
      get \
        "/candidates/schools/#{school.urn}/registrations/placement_request?uuid=#{uuid}"
    end

    it 'renders the show template' do
      expect(response).to render_template :show
    end
  end
end
