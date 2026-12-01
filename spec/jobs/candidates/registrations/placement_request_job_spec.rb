require 'rails_helper'

describe Candidates::Registrations::PlacementRequestJob, type: :job do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers
  include_context 'with a stubbed candidate school'

  let :draft do
    Candidates::RegistrationDraft.new(urn: school.urn)
  end

  let :registration_session do
    FactoryBot.build :registration_session, urn: school.urn
  end

  let :placement_request do
    FactoryBot.build :placement_request, school: school
  end

  let :school_request_confirmation_notification_link_only do
    instance_double NotifyEmail::SchoolRequestConfirmationLinkOnly, despatch_later!: true
  end

  let :candidate_request_confirmation_notification_with_confirmation_link do
    instance_double NotifyEmail::CandidateRequestConfirmationNoPii,
      despatch_later!: true
  end

  let :cancellation_url do
    'https://example.com/cancel-request/uuid'
  end

  let :placement_request_url do
    'https://example.com/placement-request/uuid'
  end

  before do
    allow(NotifyEmail::SchoolRequestConfirmationLinkOnly).to \
      receive(:new) { school_request_confirmation_notification_link_only }

    allow(NotifyEmail::CandidateRequestConfirmationNoPii).to \
      receive(:from_application_preview) { candidate_request_confirmation_notification_with_confirmation_link }

    draft.save_registration!(registration_session)
  end

  describe '#perform' do
    context 'without errors' do
      before do
        perform_enqueued_jobs do
          described_class.perform_later registration_session.uuid, cancellation_url, placement_request_url
        end
      end

      it 'notifies the school' do
        expect(NotifyEmail::SchoolRequestConfirmationLinkOnly).to \
          have_received(:new).with \
            to: school.notification_emails,
            school_name: school.name,
            placement_request_url: placement_request_url

        expect(school_request_confirmation_notification_link_only).to \
          have_received :despatch_later!
      end

      it 'notifies the candidate' do
        expect(NotifyEmail::CandidateRequestConfirmationNoPii).to \
          have_received(:from_application_preview).with \
            registration_session.email,
            instance_of(Candidates::Registrations::ApplicationPreview),
            cancellation_url

        expect(
          candidate_request_confirmation_notification_with_confirmation_link
        ).to have_received :despatch_later!
      end

      it 'deletes the registration draft' do
        expect(Candidates::RegistrationDraft.exists?(uuid: registration_session.uuid)).to be false
      end
    end

    context 'when the draft has expired' do
      before { draft.update!(expires_at: 1.second.ago) }

      it 'raises and notifies nobody' do
        expect {
          described_class.new.perform registration_session.uuid, cancellation_url, placement_request_url
        }.to raise_error ActiveRecord::RecordNotFound

        expect(NotifyEmail::SchoolRequestConfirmationLinkOnly).not_to have_received(:new)
        expect(draft.reload).to be_persisted
      end
    end

    context 'when a notification fails' do
      before do
        allow(candidate_request_confirmation_notification_with_confirmation_link)
          .to receive(:despatch_later!).and_raise(StandardError, 'notify down')
      end

      it 'keeps the draft for a retry' do
        expect {
          described_class.new.perform registration_session.uuid, cancellation_url, placement_request_url
        }.to raise_error StandardError, 'notify down'

        expect(Candidates::RegistrationDraft.exists?(uuid: registration_session.uuid)).to be true
      end
    end
  end
end
