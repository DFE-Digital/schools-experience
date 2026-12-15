require 'rails_helper'

RSpec.describe Candidates::Registration::NotifyJob do
  let(:placement_request) { create(:placement_request) }
  let(:registration) do
    create(:candidate_registration, school: placement_request.school, placement_request: placement_request,
      completed_at: Time.current, email: 'ada@example.com', has_dbs_check: true)
  end
  let(:school_email) { instance_double(NotifyEmail::SchoolRequestConfirmationLinkOnly, despatch_later!: true) }
  let(:candidate_email) { instance_double(NotifyEmail::CandidateRequestConfirmationNoPii, despatch_later!: true) }

  before do
    allow(NotifyEmail::SchoolRequestConfirmationLinkOnly).to receive(:new).and_return(school_email)
    allow(NotifyEmail::CandidateRequestConfirmationNoPii).to receive(:from_application_preview).and_return(candidate_email)
  end

  it 'emails the school and the candidate, then deletes the registration' do
    described_class.perform_now(registration.id, host: 'example.com')

    expect(school_email).to have_received(:despatch_later!)
    expect(candidate_email).to have_received(:despatch_later!)
    expect(Candidates::Registration.exists?(registration.id)).to be false
  end

  it 'does nothing when the registration has already gone' do
    registration.destroy!

    expect { described_class.perform_now(registration.id, host: 'example.com') }.not_to raise_error
    expect(school_email).not_to have_received(:despatch_later!)
  end
end
