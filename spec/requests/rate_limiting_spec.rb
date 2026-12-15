require "rails_helper"

describe "Rate limiting" do
  let(:ip) { "1.2.3.4" }

  it_behaves_like "an IP-based rate limited endpoint", "POST /candidates/feedbacks", 5, 1.minute do
    def perform_request
      key = Candidates::Feedback.model_name.param_key
      params = { key => attributes_for(:candidates_feedback) }
      post candidates_feedbacks_path, params: params, headers: { "REMOTE_ADDR" => ip }
    end
  end

  describe "candidate verification code endpoints rate limiting" do
    let(:verification_api) { instance_double(GetIntoTeachingApiClient::SchoolsExperienceApi) }
    let(:registration_session) { build(:registration_session, urn: 11_048, with: %i[personal_information]) }

    before do
      create(:bookings_school, urn: 11_048)
      allow(verification_api).to receive(:exchange_access_token_for_schools_experience_sign_up)
        .and_raise(GetIntoTeachingApiClient::ApiError)
      allow(GetIntoTeachingApiClient::SchoolsExperienceApi).to receive(:new)
        .and_return(verification_api)
      allow(Candidates::Registrations::SignInsController).to receive(:new).and_wrap_original do |original, *args|
        original.call(*args).tap do |controller|
          allow(controller).to receive(:current_registration).and_return(registration_session)
        end
      end
    end

    def code_params(email)
      { candidates_verification_code: { code: "123456", email: email, firstname: "A", lastname: "B" } }
    end

    it_behaves_like "an IP-based rate limited endpoint", "PUT /candidates/signin", 10, 1.minute do
      def perform_request
        put candidates_signin_code_path, params: code_params("#{SecureRandom.hex(4)}@example.com"), headers: { "REMOTE_ADDR" => ip }
      end
    end

    it_behaves_like "an IP-based rate limited endpoint", "PUT /candidates/verify/:school_id", 10, 1.minute do
      def perform_request
        put candidates_registration_verify_code_path(11_048), params: code_params("#{SecureRandom.hex(4)}@example.com"), headers: { "REMOTE_ADDR" => ip }
      end
    end

    it_behaves_like "an IP-based rate limited endpoint", "PUT /candidates/signin.html", 10, 1.minute do
      def perform_request
        put candidates_signin_code_path(format: :html), params: code_params("#{SecureRandom.hex(4)}@example.com"), headers: { "REMOTE_ADDR" => ip }
      end
    end

    it_behaves_like "an IP-based rate limited endpoint", "GET /candidates/verify/:school_id/:token/:uuid", 10, 1.minute do
      def perform_request
        get candidates_registration_verify_path(11_048, "token", "uuid"), params: code_params("#{SecureRandom.hex(4)}@example.com"), headers: { "REMOTE_ADDR" => ip }
      end
    end

    describe "per email address" do
      include ActiveSupport::Testing::TimeHelpers

      let(:memory_store) { ActiveSupport::Cache.lookup_store(:memory_store) }

      before { allow(Rack::Attack.cache).to receive(:store) { memory_store } }

      it "blocks further guesses for the same email even from different IPs" do
        5.times do |i|
          put candidates_signin_code_path, params: code_params("Victim@example.com"), headers: { "REMOTE_ADDR" => "10.0.0.#{i}" }
          expect(response.status).not_to eq(301)
        end

        put candidates_signin_code_path, params: code_params("victim@example.com "), headers: { "REMOTE_ADDR" => "10.0.1.1" }
        expect(response.status).to eq(301)
      end

      it "shares the email limit between sign-in and registration verification routes" do
        5.times do |i|
          put candidates_signin_code_path, params: code_params("Victim@example.com"), headers: { "REMOTE_ADDR" => "10.0.0.#{i}" }
          expect(response).to have_http_status(:ok)
        end

        get candidates_registration_verify_path(11_048, "token", "uuid"),
            params: code_params("victim@example.com "),
            headers: { "REMOTE_ADDR" => "10.0.1.1" }

        expect(response).to redirect_to("/429")
        expect(verification_api).to have_received(:exchange_access_token_for_schools_experience_sign_up).exactly(5).times
      end

      it "allows verification again after the 15-minute email window" do
        6.times do |i|
          put candidates_signin_code_path, params: code_params("victim@example.com"), headers: { "REMOTE_ADDR" => "10.0.0.#{i}" }
        end
        expect(response).to redirect_to("/429")

        travel 15.minutes + 1.second
        put candidates_signin_code_path, params: code_params("victim@example.com"), headers: { "REMOTE_ADDR" => "10.0.1.1" }

        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "when the rate limit store is unavailable" do
    before do
      allow(Rack::Attack.cache).to receive(:count).and_raise(Errno::ETIMEDOUT)
      allow(Sentry).to receive(:capture_exception)
    end

    it "lets the request through and reports the error" do
      key = Candidates::Feedback.model_name.param_key
      post candidates_feedbacks_path,
           params: { key => attributes_for(:candidates_feedback) },
           headers: { "REMOTE_ADDR" => ip }

      expect(response.status).not_to eq(301)
      expect(response).not_to have_http_status(:internal_server_error)
      expect(Sentry).to have_received(:capture_exception)
        .with(an_instance_of(Errno::ETIMEDOUT), level: :warning)
    end

    [ActiveRecord::ConnectionNotEstablished, IOError, Timeout::Error].each do |error|
      it "lets the request through and reports #{error}" do
        allow(Rack::Attack.cache).to receive(:count).and_raise(error)

        key = Candidates::Feedback.model_name.param_key
        post candidates_feedbacks_path,
             params: { key => attributes_for(:candidates_feedback) },
             headers: { "REMOTE_ADDR" => ip }

        expect(response.status).not_to eq(301)
        expect(response).not_to have_http_status(:internal_server_error)
        expect(Sentry).to have_received(:capture_exception)
          .with(an_instance_of(error), level: :warning)
      end
    end
  end

  describe "registrations endpoints rate limiting" do
    before do
      allow(Candidates::Registrations::ConfirmationEmailsController).to receive(:new).and_wrap_original do |original, *args|
        original.call(*args).tap do |controller|
          allow(controller).to receive(:current_registration).and_return(registration_session)
        end
      end
      allow(Candidates::Registrations::SendEmailConfirmationJob).to \
        receive(:perform_later)
      allow(Candidates::Registrations::RegistrationStore.instance).to receive(:store!)
    end

    let :registration_session do
      FactoryBot.build :registration_session, urn: 11_048,
                                              with: %i[
                                                personal_information
                                                contact_information
                                                education
                                                teaching_preference
                                                placement_preference
                                                background_check
                                                subject_and_date_information
                                              ]
    end

    it_behaves_like "an IP-based rate limited endpoint", "POST /candidates/schools/:school_id/registrations/confirmation_email", 3, 1.minute do
      def perform_request
        post candidates_school_registrations_confirmation_email_path(11_048), headers: { "REMOTE_ADDR" => ip }
      end
    end
  end
end
