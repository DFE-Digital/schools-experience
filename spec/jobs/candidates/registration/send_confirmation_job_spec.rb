require 'rails_helper'

RSpec.describe Candidates::Registration::SendConfirmationJob do
  let(:registration) { create(:candidate_registration, email: 'ada@example.com') }
  let(:magic_link) { instance_double(NotifyEmail::CandidateMagicLink, despatch_later!: true) }

  before { allow(NotifyEmail::CandidateMagicLink).to receive(:new).and_return(magic_link) }

  it 'emails a link carrying a token for the registration' do
    described_class.perform_now(registration.id, host: 'example.com')

    expect(NotifyEmail::CandidateMagicLink).to have_received(:new).with(
      to: 'ada@example.com', school_name: registration.school.name,
      confirmation_link: a_string_matching(%r{\Ahttps?://example\.com/candidates/schools/\d+/registration/confirmation/link\?token=})
    )
    expect(magic_link).to have_received(:despatch_later!)
  end

  it 'sends nothing for an expired registration' do
    registration.update_column(:expires_at, 1.hour.ago)

    described_class.perform_now(registration.id, host: 'example.com')

    expect(magic_link).not_to have_received(:despatch_later!)
  end
end
