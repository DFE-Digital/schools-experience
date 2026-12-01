require 'rails_helper'

describe Candidates::RegistrationDraft do
  include ActiveSupport::Testing::TimeHelpers

  let(:registration_class) { Candidates::Registrations::RegistrationSession }
  let(:step_class) { Candidates::Registrations::BackgroundCheck }
  let(:step) { build(:background_check) }

  describe 'new drafts' do
    subject { described_class.new(urn: 123456) }

    it 'gets a random URL-safe uuid before saving' do
      expect(subject.uuid).to match(/\A[\w-]+\z/)
      expect(subject.uuid).not_to eq described_class.new.uuid
    end

    it 'defaults to draft status with empty data' do
      expect(subject).to have_attributes(status: 'draft', data: {})
      expect(subject).not_to be_completed
      expect(subject).not_to be_pending_email_confirmation
    end

    it 'filters data and uuid from inspection' do
      expect(subject.inspect).not_to include(subject.uuid)
    end
  end

  describe 'validation and constraints' do
    it 'requires urn, uuid, expiry and a known status' do
      draft = described_class.new(urn: nil, uuid: nil, expires_at: nil, status: 'other')
      expect(draft).not_to be_valid
      expect(draft.errors.attribute_names).to include(:urn, :uuid, :expires_at, :status)
    end

    it 'rejects duplicate uuids in the database' do
      first = create(:candidates_registration_draft)
      dup = build(:candidates_registration_draft, uuid: first.uuid)
      expect { dup.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it 'accepts non-PostgreSQL-UUID tokens' do
      expect(create(:candidates_registration_draft, uuid: 'abc_DEF-123').reload.uuid).to eq 'abc_DEF-123'
    end
  end

  describe 'scopes' do
    let!(:live) { create(:candidates_registration_draft, expires_at: 1.minute.from_now) }
    let!(:dead) { create(:candidates_registration_draft, expires_at: 1.minute.ago) }

    it { expect(described_class.active).to contain_exactly(live) }
    it { expect(described_class.expired).to contain_exactly(dead) }

    it 'treats the exact expiry time as expired' do
      freeze_time do
        edge = create(:candidates_registration_draft, expires_at: Time.current)
        expect(described_class.expired).to include(edge)
        expect(described_class.active).not_to include(edge)
      end
    end
  end

  describe '#save_registration! and #registration_session' do
    let(:draft) { described_class.new(urn: 123456) }

    it 'round-trips step values and canonical fields' do
      registration = draft.registration_session
      registration.save(step)

      freeze_time do
        draft.save_registration!(registration)
        expect(draft.expires_at).to eq 1.day.from_now
      end

      reloaded = described_class.find(draft.id)
      expect(reloaded.data.keys).to eq [step_class.model_name.param_key]
      expect(reloaded.data).not_to include('uuid', 'urn', 'status')
      session = reloaded.registration_session
      expect(session).to be_a registration_class
      expect(session.uuid).to eq draft.uuid
      expect(session.urn).to eq 123456
      expect(session.to_h['status']).to eq 'draft'
      expect(session.background_check_attributes).to eq JSON.parse(registration.background_check_attributes.to_json)
    end

    it 'shares the draft uuid with the adapter' do
      expect(draft.registration_session.uuid).to eq draft.uuid
    end

    it 'persists status changes' do
      registration = draft.registration_session
      registration.flag_as_completed!
      draft.save_registration!(registration)
      expect(draft.reload).to be_completed
      expect(draft.registration_session).to be_completed
    end

    it 'does not mutate stored data when the adapter is changed' do
      saved = create(:candidates_registration_draft, data: { 'x' => { 'a' => 1 } })
      saved.registration_session.to_h['x']['a'] = 2
      expect(saved.data).to eq('x' => { 'a' => 1 })
    end

    it 'returns a GiTiS adapter when given a contact' do
      contact = Struct.new(:id).new(1)
      session = draft.registration_session(contact)
      expect(session).to be_a Candidates::Registrations::GitisRegistrationSession
      expect(session.gitis_contact).to eq contact
    end

    it 'restores read-only personal information regardless of JSONB key ordering' do
      personal_information = build(:personal_information)
      personal_information.read_only = true
      draft.save_step!(personal_information)

      restored = draft.reload.registration_session.personal_information

      expect(restored).to have_attributes(
        first_name: personal_information.first_name,
        last_name: personal_information.last_name,
        email: personal_information.email,
        read_only: true
      )
    end
  end

  describe '#save_step!' do
    let(:draft) { create(:candidates_registration_draft, data: { 'other_step' => { 'a' => 1 } }, expires_at: 1.hour.from_now) }

    it 'writes only the given step, preserving others, and renews expiry' do
      freeze_time do
        draft.save_step!(step)
        expect(draft.reload.expires_at).to eq 1.day.from_now
      end
      expect(draft.data['other_step']).to eq('a' => 1)
      expect(draft.data).to have_key(step_class.model_name.param_key)
    end

    it 'does not clobber steps written concurrently' do
      stale = described_class.find(draft.id)
      described_class.find(draft.id).update!(data: draft.data.merge('late' => { 'b' => 2 }))
      stale.save_step!(step)
      expect(draft.reload.data).to include('late' => { 'b' => 2 }, 'other_step' => { 'a' => 1 })
    end

    it 'leaves data and expiry unchanged for an invalid step' do
      before = draft.reload.attributes
      expect { draft.save_step!(step_class.new) }.to raise_error(ActiveModel::ValidationError)
      expect(draft.reload.attributes).to eq before
    end

    it 'rejects an expired persisted draft' do
      draft.update_columns(expires_at: Time.current)
      expect { draft.save_step!(step) }.to raise_error(ActiveRecord::RecordNotFound)
      expect(draft.reload.data).to eq('other_step' => { 'a' => 1 })
    end

    it 'saves an unsaved draft without all-step validation' do
      fresh = described_class.new(urn: 123456)
      expect { fresh.save_step!(step) }.to change(described_class, :count).by(1)
    end

    it 'does not renew expiry on reads' do
      expires = draft.expires_at
      described_class.find(draft.id).registration_session
      expect(draft.reload.expires_at).to eq expires
    end
  end
end
