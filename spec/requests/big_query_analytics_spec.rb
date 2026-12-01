require "rails_helper"

RSpec.describe "BigQuery Analytics", type: :request do
  it "sends a DFE Analytics web request event" do
    expect { get root_path }.to have_sent_analytics_event_types(:web_request)
  end

  it "sends a DFE Analytics entity event" do
    params = { candidates_feedback: build(:candidates_feedback).attributes }
    expect { post "/candidates/feedbacks", params: params }.to have_sent_analytics_event_types(:create_entity)
  end

  it "does not export registration draft answers or tokens as entity events" do
    draft = Candidates::RegistrationDraft.new(urn: 11_048)
    registration = draft.registration_session
    registration.save(build(:personal_information))

    expect { draft.save_registration!(registration) }.not_to have_sent_analytics_event_types(:create_entity)
    expect { draft.save_registration!(registration) }.not_to have_sent_analytics_event_types(:update_entity)
    expect { draft.destroy! }.not_to have_sent_analytics_event_types(:delete_entity)
  end

  it "does not export registration draft table checks" do
    create(:candidates_registration_draft)

    expect {
      DfE::Analytics::Services::EntityTableChecks.call(
        entity_name: Candidates::RegistrationDraft.table_name,
        entity_type: "entity_table_check"
      )
    }.not_to have_sent_analytics_event_types(:entity_table_check)
  end

  it "filters draft payloads and confirmation tokens from logged parameters" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)

    expect(filter.filter("uuid" => "confirmation-token", "data" => { "first_name" => "Testy" }))
      .to eq("uuid" => "[FILTERED]", "data" => "[FILTERED]")
  end
end
