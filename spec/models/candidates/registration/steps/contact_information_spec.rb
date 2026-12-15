require 'rails_helper'

RSpec.describe Candidates::Registration::Steps::ContactInformation do
  subject(:step) do
    described_class.new(building: '1 Road', postcode: 'M1 1AA', phone: '07765 432 100')
  end

  it { is_expected.to be_valid }

  it 'requires building, postcode and phone' do
    step = described_class.new
    step.validate
    expect(step.errors.attribute_names).to contain_exactly(:building, :postcode, :phone)
  end

  it 'rejects a postcode that is not a full UK postcode' do
    step.postcode = 'nonsense'
    expect(step).not_to be_valid
    expect(step.errors[:postcode]).to be_present
  end

  it 'rejects an invalid phone number' do
    step.phone = 'abc'
    expect(step).not_to be_valid
  end

  it 'limits the length of address fields' do
    step.assign_attributes(building: 'a' * 251, street: 'b' * 251, town_or_city: 'c' * 81, county: 'd' * 51)
    step.validate
    expect(step.errors.attribute_names).to contain_exactly(:building, :street, :town_or_city, :county)
  end
end
