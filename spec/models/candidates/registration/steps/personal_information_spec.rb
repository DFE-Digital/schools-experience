require 'rails_helper'

RSpec.describe Candidates::Registration::Steps::PersonalInformation do
  subject(:step) { described_class.new(first_name: 'Ada', last_name: 'Lovelace', email: ' ada@example.com ') }

  it { is_expected.to be_valid }

  it 'strips the email' do
    expect(step.email).to eq 'ada@example.com'
  end

  it 'builds a full name' do
    expect(step.full_name).to eq 'Ada Lovelace'
  end

  it 'requires names, an email and a valid email format' do
    step = described_class.new
    step.validate
    expect(step.errors.attribute_names).to contain_exactly(:first_name, :last_name, :email)

    step.email = 'nope'
    step.validate
    expect(step.errors[:email]).to be_present
  end

  it 'limits lengths' do
    step = described_class.new(first_name: 'a' * 51, last_name: 'b' * 51, email: "#{'c' * 100}@example.com")
    expect(step).not_to be_valid
    expect(step.errors.attribute_names).to contain_exactly(:first_name, :last_name, :email)
  end

  it 'does not require names when read only' do
    step = described_class.new(email: 'ada@example.com')
    step.wizard = Struct.new(:registration).new(Candidates::Registration.new(read_only: true))
    expect(step).to be_valid
  end
end
