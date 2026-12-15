require 'rails_helper'

RSpec.describe Candidates::Registration, type: :model do
  subject(:registration) { create(:candidate_registration) }

  it 'is given a unique token and a 24 hour expiry on create' do
    expect(registration.token).to be_present
    expect(registration.token).not_to eq(create(:candidate_registration).token)
    expect(registration.expires_at).to be_within(1.minute).of(24.hours.from_now)
  end

  it 'requires a school' do
    expect(described_class.new).not_to be_valid
  end

  it 'extends the expiry each time it is saved' do
    registration.update_columns(expires_at: 1.hour.from_now)
    registration.update!(first_name: 'Ada')

    expect(registration.expires_at).to be_within(1.minute).of(24.hours.from_now)
  end

  describe '.expired' do
    it 'only returns registrations that are past due' do
      past = create(:candidate_registration).tap { |r| r.update_columns(expires_at: 1.minute.ago) }

      expect(described_class.expired).to contain_exactly(past)
      expect(described_class.unexpired).to contain_exactly(registration)
    end
  end
end
