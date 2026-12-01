require "rails_helper"

describe Cron::DeleteExpiredRegistrationDraftsJob, type: :job do
  include ActiveSupport::Testing::TimeHelpers

  it "deletes expired drafts in every state and preserves live drafts" do
    travel_to Time.zone.local(2026, 12, 1, 12) do
      %w[draft pending_email_confirmation completed].each do |status|
        Candidates::RegistrationDraft.create!(urn: 11_048, status: status, expires_at: Time.current)
      end
      live = Candidates::RegistrationDraft.create!(urn: 11_048, expires_at: 1.minute.from_now)

      described_class.perform_now
      described_class.perform_now

      expect(Candidates::RegistrationDraft.pluck(:id)).to eq([live.id])
    end
  end
end
