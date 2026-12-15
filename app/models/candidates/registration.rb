module Candidates
  class Registration < ApplicationRecord
    include Expirable
    include GitisPrefill
    include Completable

    self.table_name = 'candidate_registrations'

    PERSONAL_DATA = %i[
      first_name last_name email building street town_or_city county postcode phone
      degree_stage degree_stage_explaination degree_subject teaching_stage
      subject_first_choice subject_second_choice objectives availability
    ].freeze

    encrypts(*PERSONAL_DATA)

    has_secure_token :token
    generates_token_for :email_confirmation, expires_in: Expirable::LIFETIME do
      email
    end

    belongs_to :school, class_name: 'Bookings::School', foreign_key: :bookings_school_id, inverse_of: false
    belongs_to :placement_request, class_name: 'Bookings::PlacementRequest', optional: true
    belongs_to :placement_date, class_name: 'Bookings::PlacementDate', foreign_key: :bookings_placement_date_id,
      optional: true, inverse_of: false
    belongs_to :subject, class_name: 'Bookings::Subject', foreign_key: :bookings_subject_id,
      optional: true, inverse_of: false
  end
end
