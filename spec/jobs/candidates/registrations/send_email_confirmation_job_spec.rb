require 'rails_helper'

describe Candidates::Registrations::SendEmailConfirmationJob, type: :job do
  include ActiveJob::TestHelper
  include_context 'with a stubbed candidate school'

  let(:registration_session) { FactoryBot.build :registration_session }
  let(:uuid) { registration_session.uuid }
  let(:host) { 'www.example.com' }
  let(:template_id) { NotifyEmail::CandidateMagicLink.template_id }

  before do
    allow(SecureRandom).to receive(:urlsafe_base64) { uuid }
    allow(NotifyService.instance).to receive :send_email
    Candidates::RegistrationDraft.new(urn: registration_session.urn)
      .save_registration!(registration_session)
  end

  describe '#perform' do
    before do
      perform_enqueued_jobs do
        described_class.perform_later uuid, host
      end
    end

    it 'delivers the email' do
      expect(NotifyService.instance).to have_received(:send_email).with \
        template_id: template_id,
        email_address: registration_session.email,
        personalisation: {
          school_name: registration_session.school_name,
          confirmation_link: 'https://www.example.com/candidates/confirm/some-uuid'
        }
    end

    context 'when the draft has expired' do
      before do
        Candidates::RegistrationDraft.find_by!(uuid: uuid).update!(expires_at: 1.second.ago)
      end

      it 'raises rather than sending an email' do
        expect { described_class.new.perform uuid, host }.to \
          raise_error ActiveRecord::RecordNotFound
      end
    end
  end
end
