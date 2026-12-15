FactoryBot.define do
  factory :candidate_registration, class: 'Candidates::Registration' do
    association :school, factory: :bookings_school
  end
end
