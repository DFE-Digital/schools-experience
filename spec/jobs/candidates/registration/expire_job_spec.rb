require 'rails_helper'

RSpec.describe Candidates::Registration::ExpireJob do
  it 'deletes only expired registrations' do
    stale = create(:candidate_registration)
    stale.update_column(:expires_at, 1.hour.ago)
    fresh = create(:candidate_registration)

    described_class.perform_now

    expect(Candidates::Registration.all).to contain_exactly(fresh)
  end
end
