require 'rails_helper'

RSpec.describe Rack::Attack do
  describe 'registration confirmation throttle' do
    let(:throttle) { described_class.throttles.fetch('registrations/confirmation_email req/ip') }

    it 'continues throttling confirmation routes with format suffixes and trailing slashes' do
      ['/candidates/schools/1/registration/confirmation.html', '/candidates/schools/1/registration/confirmation/resend.json/'].each do |path|
        request = Rack::Attack::Request.new(Rack::MockRequest.env_for(path, method: 'POST'))

        expect(throttle.block.call(request)).to eq request.ip
      end
    end
  end
end
