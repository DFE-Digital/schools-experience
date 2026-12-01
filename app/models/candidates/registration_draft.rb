module Candidates
  class RegistrationDraft < ApplicationRecord
    self.filter_attributes += %i[uuid data]

    STATUSES = [
      'draft',
      Registrations::RegistrationSession::PENDING_EMAIL_CONFIRMATION_STATUS,
      Registrations::RegistrationSession::COMPLETED_STATUS
    ].freeze
    CANONICAL_KEYS = %w[uuid urn status].freeze
    LIFETIME = 1.day

    attribute :uuid, :string, default: -> { SecureRandom.urlsafe_base64 }

    validates :uuid, presence: true
    validates :urn, presence: true
    validates :expires_at, presence: true
    validates :status, inclusion: { in: STATUSES }

    scope :active, -> { where(arel_table[:expires_at].gt(Time.current)) }
    scope :expired, -> { where(arel_table[:expires_at].lteq(Time.current)) }

    def registration_session(contact = nil)
      payload = data.deep_dup.merge('uuid' => uuid, 'urn' => urn, 'status' => status)

      if contact
        Registrations::GitisRegistrationSession.new(payload, contact)
      else
        Registrations::RegistrationSession.new(payload)
      end
    end

    def save_registration!(registration)
      payload = JSON.parse(registration.to_h.to_json)

      assign_attributes \
        uuid: payload['uuid'],
        urn: payload['urn'],
        status: payload['status'] || status,
        data: payload.except(*CANONICAL_KEYS),
        expires_at: LIFETIME.from_now

      save!
    end

    def save_step!(form_model)
      form_model.validate!

      transaction do
        # Lock and reload so unrelated steps written meanwhile are preserved
        if persisted?
          lock!
          raise ActiveRecord::RecordNotFound unless expires_at.future?
        end

        registration = registration_session
        registration.save(form_model)
        save_registration!(registration)
      end
    end

    def completed?
      status == Registrations::RegistrationSession::COMPLETED_STATUS
    end

    def pending_email_confirmation?
      status == Registrations::RegistrationSession::PENDING_EMAIL_CONFIRMATION_STATUS
    end
  end
end
