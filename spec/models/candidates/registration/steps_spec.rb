require 'rails_helper'

RSpec.describe Candidates::Registration::Steps do
  [Candidates::Registration::Steps::PlacementPreference => :objectives,
   Candidates::Registration::Steps::AvailabilityPreference => :availability].each do |pair|
    pair.each do |klass, attribute|
      describe klass do
        it "requires #{attribute} and limits it to 150 words" do
          expect(klass.new).not_to be_valid
          expect(klass.new(attribute => 'word ' * 150)).not_to be_valid
          expect(klass.new(attribute => 'word ' * 149)).to be_valid
        end
      end
    end
  end

  describe Candidates::Registration::Steps::BackgroundCheck do
    it 'requires a yes or no answer' do
      expect(described_class.new).not_to be_valid
      expect(described_class.new(has_dbs_check: false)).to be_valid
      expect(described_class.new(has_dbs_check: true)).to be_valid
    end
  end
end
