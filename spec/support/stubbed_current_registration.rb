shared_context 'with a stubbed current registration' do
  let(:registration_draft) do
    Candidates::RegistrationDraft.new(
      urn: registration_session.urn,
      uuid: registration_session.uuid,
      status: registration_session.to_h.fetch("status", "draft"),
      data: registration_session.to_h.except("urn", "uuid", "status")
    )
  end

  before do
    allow_any_instance_of(described_class) # rubocop:disable RSpec/AnyInstance -- request specs create controller instances internally, and this composes with other instance stubs.
      .to receive(:current_registration).and_return(registration_session)
    allow_any_instance_of(described_class) # rubocop:disable RSpec/AnyInstance -- keep the persistence fixture aligned with the stubbed adapter.
      .to receive(:current_registration_draft).and_return(registration_draft)
  end
end
