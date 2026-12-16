require "rails_helper"

RSpec.describe "Mission Control Jobs", type: :request do
  let(:credentials) do
    ActionController::HttpAuthentication::Basic.encode_credentials("user", "pass")
  end

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("SECURE_USERNAME").and_return("user")
    allow(ENV).to receive(:[]).with("SECURE_PASSWORD").and_return("pass")
    allow(Rails).to receive(:env).and_return("staging".inquiry)
    allow(MissionControl::Jobs).to receive_messages(http_basic_auth_user: "user", http_basic_auth_password: "pass")
  end

  it "rejects requests without the existing basic authentication" do
    get "/jobs"

    expect(response).to have_http_status(:unauthorized)
  end

  it "serves the dashboard with the existing basic authentication" do
    get "/jobs", headers: { "HTTP_AUTHORIZATION" => credentials }

    expect(response.status).to be_in([200, 302])
  end

  it "keeps authentication when routes are reloaded after serving the dashboard" do
    get "/jobs", headers: { "HTTP_AUTHORIZATION" => credentials }
    Rails.application.reload_routes!

    get "/jobs"

    expect(response).to have_http_status(:unauthorized)
  end

  it "uses only the Solid Queue adapter" do
    expect(MissionControl::Jobs.adapters).to eq([:solid_queue])
  end

  it "redacts job arguments from the job detail and raw data views" do
    original_adapter = Candidates::Registrations::SendEmailConfirmationJob.queue_adapter
    Candidates::Registrations::SendEmailConfirmationJob.queue_adapter = :solid_queue
    registration_uuid = "private-registration-id"
    host = "private.example.com"
    job = Candidates::Registrations::SendEmailConfirmationJob.perform_later(registration_uuid: registration_uuid, host: host)

    get "/jobs/jobs/#{job.job_id}", headers: { "HTTP_AUTHORIZATION" => credentials }

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(registration_uuid, host)
    expect(response.body).to include("[FILTERED]")
  ensure
    Candidates::Registrations::SendEmailConfirmationJob.queue_adapter = original_adapter
  end
end
