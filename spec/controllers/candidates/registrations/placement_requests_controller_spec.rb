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

  def seed_draft(session)
    Candidates::RegistrationDraft.new(urn: session.urn).save_registration!(session)
  end

  def draft_for(uuid)
    Candidates::RegistrationDraft.find_by!(uuid: uuid)
  end

  before do
    seed_draft registration_session

    allow(Candidates::Registrations::PlacementRequestJob).to \
      receive(:perform_later).and_return(true)

    allow(Bookings::Gitis::SchoolExperience).to \
      receive(:from_placement_request) { school_experience }

    allow(school_experience).to \
      receive(:write_to_gitis_contact)
  end

  describe '#create' do
    before do
      @placement_request_count = Bookings::PlacementRequest.count
    end

    context 'when uuid not found' do
      before do
        placement_request_count
        get "/candidates/confirm/bad-uuid"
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

    context 'when the draft has expired' do
      before do
        placement_request_count
        draft_for(uuid).update!(expires_at: 1.second.ago)
        get "/candidates/confirm/#{uuid}"
      end

      it 'renders the session expired view without side effects' do
        expect(response).to render_template :session_expired
        expect(Bookings::PlacementRequest.count).to eq placement_request_count
        expect(Candidates::Registrations::PlacementRequestJob).not_to have_received :perform_later
      end
    end

    context 'when the GiTiS write fails' do
      before do
        allow(school_experience).to receive(:write_to_gitis_contact).and_raise(StandardError, 'gitis down')
        placement_request_count
      end

      it 'keeps the draft payload and creates no local request' do
        expect { get "/candidates/confirm/#{uuid}" }.to raise_error StandardError, 'gitis down'

        draft = draft_for(uuid)
        expect(draft).not_to be_completed
        expect(draft.registration_session.to_h.as_json.except('status')).to \
          eq registration_session.to_h.as_json.except('status')
        expect(Bookings::PlacementRequest.count).to eq placement_request_count
        expect(Candidates::Registrations::PlacementRequestJob).not_to have_received :perform_later
      end
    end

    context 'when uuid found' do
      context 'when registration job already enqueued' do
        before do
          get "/candidates/confirm/#{uuid}"
          placement_request_count
          get "/candidates/confirm/#{uuid}"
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
            get "/candidates/confirm/#{uuid}"
          end

          let :stored_registration_session do
            draft_for(uuid).registration_session
          end

          it 'marks the registration as completed and retains the payload' do
            expect(stored_registration_session).to be_completed
            expect(stored_registration_session.personal_information.attributes.slice('first_name', 'last_name', 'email')).to \
              eq registration_session.personal_information.attributes.slice('first_name', 'last_name', 'email')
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
            seed_draft incomplete_registration_session

            get "/candidates/confirm/#{incomplete_registration_session.uuid}"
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

  context 'with simultaneous confirmation requests' do
    self.use_transactional_tests = false

    let(:school_urn) { 987_654 }

    after do
      school_type = school.school_type
      candidates = Bookings::PlacementRequest.where(school: school).pluck(:candidate_id)
      Bookings::PlacementRequest.where(school: school).destroy_all
      Bookings::Candidate.where(id: candidates).destroy_all
      Candidates::RegistrationDraft.where(uuid: uuid).delete_all
      school.destroy!
      school_type.reload.destroy!
    end

    it 'creates one placement request and enqueues its notifications once' do
      arrivals = Queue.new
      release = Queue.new
      allow_any_instance_of(Candidates::RegistrationDraft) # rubocop:disable RSpec/AnyInstance -- hold both independently loaded requests at the submission boundary.
        .to receive(:with_lock).and_wrap_original do |original, &block|
          arrivals << true
          original.call(&block)
        end
      allow(school_experience).to receive(:write_to_gitis_contact) { release.pop }

      threads = 2.times.map do
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            client = ActionDispatch::Integration::Session.new(Rails.application)
            client.get("/candidates/confirm/#{uuid}")
            client.response.status
          end
        end
      end

      Timeout.timeout(10) { 2.times { arrivals.pop } }
      2.times { release << true }

      expect(threads.map(&:value)).to eq([302, 302])
      expect(Bookings::PlacementRequest.where(school: school).count).to eq(1)
      expect(Candidates::Registrations::PlacementRequestJob).to have_received(:perform_later).once
      expect(school_experience).to have_received(:write_to_gitis_contact).once
    ensure
      2.times { release << true } if release
      threads&.each(&:join)
    end
  end
end
