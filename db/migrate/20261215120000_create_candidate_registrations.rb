class CreateCandidateRegistrations < ActiveRecord::Migration[8.1]
  def change
    create_table :candidate_registrations do |t|
      t.string :token, null: false
      t.references :bookings_school, null: false, foreign_key: { to_table: :bookings_schools }
      t.datetime :expires_at, null: false
      t.datetime :email_confirmed_at
      t.datetime :completed_at
      t.string :gitis_contact_id
      t.references :placement_request, foreign_key: { to_table: :bookings_placement_requests }

      # Personal data columns are encrypted, so they are text rather than length-limited strings.
      t.text :first_name
      t.text :last_name
      t.text :email
      t.boolean :read_only, null: false, default: false
      t.text :building
      t.text :street
      t.text :town_or_city
      t.text :county
      t.text :postcode
      t.text :phone
      t.text :degree_stage
      t.text :degree_stage_explaination
      t.text :degree_subject
      t.text :teaching_stage
      t.text :subject_first_choice
      t.text :subject_second_choice
      t.text :objectives
      t.text :availability
      t.boolean :has_dbs_check
      t.references :bookings_placement_date, foreign_key: { to_table: :bookings_placement_dates }
      t.references :bookings_subject, foreign_key: { to_table: :bookings_subjects }

      t.timestamps
    end

    add_index :candidate_registrations, :token, unique: true
    add_index :candidate_registrations, :expires_at
  end
end
