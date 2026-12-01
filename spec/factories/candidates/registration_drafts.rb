FactoryBot.define do
  factory :candidates_registration_draft, class: 'Candidates::RegistrationDraft' do
    urn { 123456 }
    data { {} }
    expires_at { 1.day.from_now }
  end
end
