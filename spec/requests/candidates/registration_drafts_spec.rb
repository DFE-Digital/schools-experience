require "rails_helper"

describe "Registration draft references", type: :request do
  include ActiveSupport::Testing::TimeHelpers
  include_context "with a stubbed candidate school"

  let(:cookie_name) { "candidates_registration_#{school.urn}" }

  def save_personal_information(urn = school.urn, first_name: "Testy")
    post "/candidates/schools/#{urn}/registrations/personal_information", params: {
      candidates_registrations_personal_information: {
        first_name: first_name, last_name: "Candidate", email: "unknown@example.com"
      }
    }
  end

  def sign_in(contact)
    allow_any_instance_of(GetIntoTeachingApiClient::SchoolsExperienceApi) # rubocop:disable RSpec/AnyInstance -- return an explicit identity through the real verification endpoint.
      .to receive(:exchange_access_token_for_schools_experience_sign_up).and_return(contact)
    put candidates_signin_code_path, params: {
      candidates_verification_code: {
        code: "123456", email: contact.email, firstname: contact.first_name, lastname: contact.last_name
      }
    }
  end

  it "persists a valid step and resumes it without keeping answers in the Rails session" do
    save_personal_information

    draft = Candidates::RegistrationDraft.last
    expect(draft.registration_session.personal_information.first_name).to eq("Testy")
    expect(cookies[cookie_name]).to be_present
    expect(session[:registrations]).to be_nil

    get "/candidates/schools/#{school.urn}/registrations/personal_information/edit"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('value="Testy"')
  end

  it "does not persist drafts for a read or an invalid step" do
    expect {
      get "/candidates/schools/#{school.urn}/registrations/personal_information/new"
      post "/candidates/schools/#{school.urn}/registrations/personal_information",
           params: { candidates_registrations_personal_information: { first_name: "" } }
    }.not_to change(Candidates::RegistrationDraft, :count)
    expect(cookies[cookie_name]).to be_blank
  end

  it "keeps independent references and answers for different schools" do
    other_school = create(:bookings_school, urn: 123_456)
    save_personal_information(first_name: "First")
    first_reference = cookies[cookie_name]
    save_personal_information(other_school.urn, first_name: "Second")

    expect(cookies[cookie_name]).to eq(first_reference)
    expect(Candidates::RegistrationDraft.find_by!(urn: school.urn)
      .registration_session.personal_information.first_name).to eq("First")
    expect(Candidates::RegistrationDraft.find_by!(urn: other_school.urn)
      .registration_session.personal_information.first_name).to eq("Second")

    get "/candidates/schools/#{school.urn}/registrations/personal_information/edit"
    expect(response.body).to include('value="First"')
  end

  it "does not resume a tampered cookie" do
    save_personal_information
    cookies[cookie_name] = "#{cookies[cookie_name]}tampered"

    get "/candidates/schools/#{school.urn}/registrations/personal_information/edit"

    expect(response).to have_http_status(:redirect)
    expect(response.body).not_to include("Testy")
  end

  it "does not resume a signed reference under another school" do
    other_school = create(:bookings_school, urn: 123_456)
    save_personal_information
    cookies["candidates_registration_#{other_school.urn}"] = cookies[cookie_name]

    get "/candidates/schools/#{other_school.urn}/registrations/personal_information/edit"

    expect(response).to have_http_status(:redirect)
    expect(response.body).not_to include("Testy")
  end

  it "renews an active browser reference on read without extending data expiry" do
    save_personal_information
    draft = Candidates::RegistrationDraft.last
    expiry = draft.expires_at
    reference = cookies[cookie_name]

    travel 10.minutes do
      get "/candidates/schools/#{school.urn}/registrations/personal_information/edit"

      header = Array(response.headers["set-cookie"]).find { |value| value.start_with?("#{cookie_name}=") }
      expires_at = Time.httpdate(header[/expires=([^;]+)/i, 1])
      expect(expires_at).to be_within(1.second).of(Rails.application.config.session_options.fetch(:expire_after).from_now)
    end

    expect(cookies[cookie_name]).not_to eq(reference)
    expect(draft.reload.expires_at).to eq(expiry)
  end

  it "does not revert a concurrent submission or overwrite its newer answers" do
    save_personal_information
    draft = Candidates::RegistrationDraft.last
    draft.save_registration!(build(:registration_session, urn: school.urn, uuid: draft.uuid))
    key = Candidates::Registrations::PersonalInformation.model_name.param_key
    allow_any_instance_of(Candidates::Registrations::ConfirmationEmailsController) # rubocop:disable RSpec/AnyInstance -- interleave a newer write after the request has loaded its adapter.
      .to receive(:persist_registration!).and_wrap_original do |original|
        latest = Candidates::RegistrationDraft.find(draft.id)
        latest.update!(
          status: "completed",
          data: latest.data.merge(key => latest.data.fetch(key).merge("first_name" => "Latest"))
        )
        original.call
      end

    post candidates_school_registrations_confirmation_email_path(school)

    expect(draft.reload).to be_completed
    expect(draft.registration_session.personal_information.first_name).to eq("Latest")
  end

  it "rejects an expired draft even while the cookie and Rails session remain valid" do
    save_personal_information
    Candidates::RegistrationDraft.last.update!(expires_at: Time.current)

    get "/candidates/schools/#{school.urn}/registrations/personal_information/edit"

    expect(response).to have_http_status(:redirect)
  end

  it "does not revive a draft when the Rails session has been lost" do
    save_personal_information
    Rails.cache.clear

    get "/candidates/schools/#{school.urn}/registrations/personal_information/edit"

    expect(response).to have_http_status(:redirect)
  end

  it "rejects replay of a reference after a candidate identity change" do
    save_personal_information
    original = Candidates::RegistrationDraft.last
    reference = cookies[cookie_name]
    first_contact = build(:api_schools_experience_sign_up_with_name)
    second_contact = build(:api_schools_experience_sign_up_with_name)
    sign_in(first_contact)
    sign_in(second_contact)
    expect(Bookings::Candidate.confirmed.pluck(:gitis_uuid))
      .to contain_exactly(first_contact.candidate_id, second_contact.candidate_id)
    expect(cookies[cookie_name]).to be_blank

    cookies[cookie_name] = reference
    expect { save_personal_information }.to change(Candidates::RegistrationDraft, :count).by(1)
    expect(original.reload.registration_session.personal_information.first_name).to eq("Testy")
  end

  it "keeps drafts on sign-out but rejects their references when another candidate signs in" do
    first_contact = build(:api_schools_experience_sign_up_with_name)
    second_contact = build(:api_schools_experience_sign_up_with_name)
    sign_in(first_contact)
    save_personal_information
    original = Candidates::RegistrationDraft.last
    reference = cookies[cookie_name]

    get candidates_signout_path
    expect(cookies[cookie_name]).to eq(reference)
    expect(Candidates::RegistrationDraft.exists?(original.id)).to be true

    sign_in(first_contact)
    expect(cookies[cookie_name]).to eq(reference)
    get candidates_signout_path

    sign_in(second_contact)
    expect(cookies[cookie_name]).to be_blank

    cookies[cookie_name] = reference
    expect { save_personal_information }.to change(Candidates::RegistrationDraft, :count).by(1)
    expect(original.reload.registration_session.personal_information.first_name).to eq(first_contact.first_name)
  end

  it "removes references when the whole Rails session is cleared" do
    save_personal_information
    reference = cookies[cookie_name]

    get logout_schools_session_path
    expect(cookies[cookie_name]).to be_blank

    cookies[cookie_name] = reference
    get "/candidates/schools/#{school.urn}/registrations/personal_information/edit"
    expect(response).to have_http_status(:redirect)
  end

  it "sets a signed HttpOnly SameSite=Lax reference without personal data" do
    save_personal_information

    header = response.headers["set-cookie"]
    reference = Array(header).find { |value| value.start_with?("#{cookie_name}=") }
    expect(reference).to include("HttpOnly", "SameSite=Lax")
    expect(reference).not_to include("unknown", "Testy")
  end

  it "marks the signed reference Secure on HTTPS" do
    https!
    save_personal_information

    expect(response.headers["set-cookie"]).to include("; secure;")
  end
end
