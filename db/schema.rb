# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_15_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "address_standardizer"
  enable_extension "pg_catalog.plpgsql"
  enable_extension "postgis"

  create_table "bookings_bookings", force: :cascade do |t|
    t.date "date", null: false
    t.integer "bookings_subject_id", null: false
    t.integer "bookings_placement_request_id", null: false
    t.integer "bookings_school_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "placement_details"
    t.string "contact_name"
    t.string "contact_number"
    t.string "contact_email"
    t.text "location"
    t.string "candidate_instructions"
    t.integer "duration", default: 1, null: false
    t.datetime "accepted_at", precision: nil
    t.boolean "attended"
    t.string "experience_type"
    t.index %w[bookings_placement_request_id], name: "index_bookings_bookings_on_bookings_placement_request_id", unique: true
    t.index %w[bookings_school_id], name: "index_bookings_bookings_on_bookings_school_id"
    t.index %w[bookings_subject_id], name: "index_bookings_bookings_on_bookings_subject_id"
  end

  create_table "bookings_candidates", force: :cascade do |t|
    t.uuid "gitis_uuid", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.datetime "confirmed_at", precision: nil
    t.boolean "created_in_gitis", default: false
    t.index %w[gitis_uuid], name: "index_bookings_candidates_on_gitis_uuid", unique: true
  end

  create_table "bookings_phases", force: :cascade do |t|
    t.string "name", limit: 32, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "position"
    t.integer "edubase_id"
    t.boolean "supports_subjects", default: true, null: false
    t.index %w[name], name: "index_bookings_phases_on_name", unique: true
    t.index %w[position], name: "index_bookings_phases_on_position", unique: true
  end

  create_table "bookings_placement_date_subjects", force: :cascade do |t|
    t.bigint "bookings_placement_date_id"
    t.bigint "bookings_subject_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index %w[bookings_placement_date_id], name: "index_placement_date_subject_on_date_id"
    t.index %w[bookings_subject_id], name: "index_placement_date_subject_on_subject_id"
  end

  create_table "bookings_placement_dates", force: :cascade do |t|
    t.date "date", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "duration", default: 1, null: false
    t.boolean "active", default: true, null: false
    t.integer "bookings_school_id", null: false
    t.integer "max_bookings_count"
    t.datetime "published_at", precision: nil
    t.boolean "subject_specific", default: false, null: false
    t.boolean "supports_subjects"
    t.boolean "virtual"
    t.integer "end_availability_offset", default: 0, null: false
    t.integer "start_availability_offset", default: 60, null: false
    t.boolean "recurring", default: false
    t.boolean "publishable", default: false
    t.index %w[bookings_school_id], name: "index_bookings_placement_dates_on_bookings_school_id"
  end

  create_table "bookings_placement_request_cancellations", force: :cascade do |t|
    t.bigint "bookings_placement_request_id"
    t.text "reason"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "cancelled_by", null: false
    t.datetime "sent_at", precision: nil
    t.text "extra_details"
    t.datetime "viewed_at", precision: nil
    t.string "rejection_category"
    t.boolean "fully_booked", default: false
    t.boolean "accepted_on_ttc", default: false
    t.boolean "date_not_available", default: false
    t.boolean "no_relevant_degree", default: false
    t.boolean "no_phase_availability", default: false
    t.boolean "candidate_not_local", default: false
    t.boolean "duplicate", default: false
    t.boolean "info_not_provided", default: false
    t.boolean "cancelation_requested", default: false
    t.boolean "wrong_choice_secondary", default: false
    t.boolean "wrong_choice_primary", default: false
    t.boolean "other", default: false
    t.index %w[bookings_placement_request_id], name: "index_cancellations_on_bookings_placement_request_id", unique: true
    t.index %w[rejection_category], name: "index_bookings_placement_request_cancellations_category"
  end

  create_table "bookings_placement_requests", force: :cascade do |t|
    t.text "objectives", null: false
    t.integer "urn", null: false
    t.string "degree_stage", null: false
    t.text "degree_stage_explaination"
    t.string "degree_subject", null: false
    t.string "teaching_stage", null: false
    t.string "subject_first_choice", null: false
    t.string "subject_second_choice", null: false
    t.boolean "has_dbs_check", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "availability"
    t.integer "bookings_placement_date_id"
    t.integer "bookings_school_id"
    t.string "token"
    t.uuid "analytics_tracking_uuid"
    t.datetime "viewed_at", precision: nil
    t.bigint "candidate_id"
    t.bigint "bookings_subject_id"
    t.datetime "under_consideration_at", precision: nil
    t.string "experience_type"
    t.index %w[bookings_placement_date_id], name: "index_bookings_placement_requests_on_bookings_placement_date_id"
    t.index %w[bookings_school_id], name: "index_bookings_placement_requests_on_bookings_school_id"
    t.index %w[bookings_subject_id], name: "index_bookings_placement_requests_on_bookings_subject_id"
    t.index %w[candidate_id], name: "index_bookings_placement_requests_on_candidate_id"
    t.index %w[token], name: "index_bookings_placement_requests_on_token", unique: true
  end

  create_table "bookings_profiles", force: :cascade do |t|
    t.bigint "school_id"
    t.string "dbs_required"
    t.text "dbs_policy"
    t.text "individual_requirements"
    t.boolean "primary_phase", null: false
    t.boolean "secondary_phase", null: false
    t.boolean "college_phase", null: false
    t.boolean "key_stage_early_years", null: false
    t.boolean "key_stage_1", null: false
    t.boolean "key_stage_2", null: false
    t.text "description_details"
    t.boolean "dress_code_business", null: false
    t.boolean "dress_code_cover_tattoos", null: false
    t.boolean "dress_code_remove_piercings", null: false
    t.boolean "dress_code_smart_casual", null: false
    t.text "dress_code_other_details"
    t.boolean "parking_provided", null: false
    t.text "parking_details", null: false
    t.text "disabled_facilities"
    t.string "start_time", null: false
    t.string "end_time", null: false
    t.boolean "flexible_on_times", null: false
    t.text "experience_details"
    t.text "teacher_training_info"
    t.string "teacher_training_url"
    t.string "admin_contact_full_name", null: false
    t.string "admin_contact_email", null: false
    t.string "admin_contact_phone", null: false
    t.decimal "administration_fee_amount_pounds", precision: 6, scale: 2
    t.text "administration_fee_description"
    t.string "administration_fee_interval"
    t.text "administration_fee_payment_method"
    t.decimal "dbs_fee_amount_pounds", precision: 6, scale: 2
    t.text "dbs_fee_description"
    t.string "dbs_fee_interval"
    t.text "dbs_fee_payment_method"
    t.decimal "other_fee_amount_pounds", precision: 6, scale: 2
    t.text "other_fee_description"
    t.string "other_fee_interval"
    t.text "other_fee_payment_method"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "flexible_on_times_details"
    t.string "admin_contact_email_secondary"
    t.boolean "dbs_requires_check"
    t.text "dbs_policy_details"
    t.boolean "supports_access_needs"
    t.text "access_needs_description"
    t.boolean "disability_confident"
    t.boolean "has_access_needs_policy"
    t.string "access_needs_policy_url"
    t.string "dbs_policy_conditions"
    t.index %w[school_id], name: "index_bookings_profiles_on_school_id", unique: true
  end

  create_table "bookings_school_searches", force: :cascade do |t|
    t.string "query", limit: 128
    t.string "location", limit: 128
    t.integer "radius", default: 10
    t.integer "subjects", array: true
    t.integer "phases", array: true
    t.integer "max_fee"
    t.integer "page"
    t.integer "number_of_results", default: 0
    t.geography "coordinates", limit: { srid: 4326, type: "st_point", geographic: true }
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.uuid "analytics_tracking_uuid"
    t.integer "dbs_policies", array: true
    t.boolean "disability_confident"
    t.boolean "parking"
  end

  create_table "bookings_school_types", force: :cascade do |t|
    t.string "name", limit: 64, null: false
    t.integer "edubase_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index %w[name], name: "index_bookings_school_types_on_name", unique: true
  end

  create_table "bookings_schools", force: :cascade do |t|
    t.string "name", limit: 128, null: false
    t.geography "coordinates", limit: { srid: 4326, type: "st_point", geographic: true }
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "fee", default: 0, null: false
    t.integer "urn", null: false
    t.string "website"
    t.string "address_1", null: false
    t.string "address_2"
    t.string "address_3"
    t.string "town"
    t.string "county"
    t.string "postcode", null: false
    t.integer "bookings_school_type_id", null: false
    t.string "contact_email", limit: 64
    t.text "placement_info"
    t.boolean "teacher_training_provider", default: false, null: false
    t.text "teacher_training_info"
    t.text "primary_key_stage_info"
    t.text "availability_info", default: "This school has not yet provided their availability for offering school experience. You can still request experience with this school and they will contact you when they have availability.", null: false
    t.string "teacher_training_website"
    t.boolean "enabled", default: false, null: false
    t.boolean "availability_preference_fixed", default: false
    t.integer "views", default: 0, null: false
    t.uuid "dfe_signin_organisation_uuid"
    t.string "experience_type", default: "inschool", null: false
    t.index %w[coordinates], name: "index_bookings_schools_on_coordinates", using: :gist
    t.index %w[name], name: "index_bookings_schools_on_name"
    t.index %w[urn], name: "index_bookings_schools_on_urn", unique: true
  end

  create_table "bookings_schools_phases", force: :cascade do |t|
    t.integer "bookings_school_id", null: false
    t.integer "bookings_phase_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index %w[bookings_school_id bookings_phase_id], name: "index_bookings_schools_phases_school_id_and_phase_id", unique: true
  end

  create_table "bookings_schools_subjects", force: :cascade do |t|
    t.integer "bookings_school_id", null: false
    t.integer "bookings_subject_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index %w[bookings_school_id bookings_subject_id], name: "index_bookings_schools_subjects_school_id_and_subject_id", unique: true
  end

  create_table "bookings_subjects", force: :cascade do |t|
    t.string "name", limit: 64, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "hidden", default: false
    t.boolean "secondary_subject", default: true, null: false
    t.index %w[hidden], name: "index_bookings_subjects_on_hidden"
    t.index %w[name], name: "index_bookings_subjects_on_name", unique: true
  end

  create_table "candidate_registrations", force: :cascade do |t|
    t.string "token", null: false
    t.bigint "bookings_school_id", null: false
    t.datetime "expires_at", null: false
    t.datetime "email_confirmed_at"
    t.datetime "completed_at"
    t.string "gitis_contact_id"
    t.bigint "placement_request_id"
    t.text "first_name"
    t.text "last_name"
    t.text "email"
    t.boolean "read_only", default: false, null: false
    t.text "building"
    t.text "street"
    t.text "town_or_city"
    t.text "county"
    t.text "postcode"
    t.text "phone"
    t.text "degree_stage"
    t.text "degree_stage_explaination"
    t.text "degree_subject"
    t.text "teaching_stage"
    t.text "subject_first_choice"
    t.text "subject_second_choice"
    t.text "objectives"
    t.text "availability"
    t.boolean "has_dbs_check"
    t.bigint "bookings_placement_date_id"
    t.bigint "bookings_subject_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[bookings_placement_date_id], name: "index_candidate_registrations_on_bookings_placement_date_id"
    t.index %w[bookings_school_id], name: "index_candidate_registrations_on_bookings_school_id"
    t.index %w[bookings_subject_id], name: "index_candidate_registrations_on_bookings_subject_id"
    t.index %w[expires_at], name: "index_candidate_registrations_on_expires_at"
    t.index %w[placement_request_id], name: "index_candidate_registrations_on_placement_request_id"
    t.index %w[token], name: "index_candidate_registrations_on_token", unique: true
  end

  create_table "candidates_booking_feedbacks", force: :cascade do |t|
    t.bigint "bookings_booking_id"
    t.boolean "gave_realistic_impression"
    t.boolean "covered_subject_of_interest"
    t.boolean "influenced_decision"
    t.boolean "intends_to_apply"
    t.integer "effect_on_decision"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[bookings_booking_id], name: "index_candidates_booking_feedbacks_on_bookings_booking_id", unique: true
  end

  create_table "candidates_session_tokens", force: :cascade do |t|
    t.string "token", null: false
    t.bigint "candidate_id", null: false
    t.datetime "expired_at", precision: nil
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.datetime "confirmed_at", precision: nil
    t.index %w[candidate_id], name: "index_candidates_session_tokens_on_candidate_id"
    t.index %w[token], name: "index_candidates_session_tokens_on_token", unique: true
  end

  create_table "delayed_jobs", force: :cascade do |t|
    t.integer "priority", default: 0, null: false
    t.integer "attempts", default: 0, null: false
    t.text "handler", null: false
    t.text "last_error"
    t.datetime "run_at", precision: nil
    t.datetime "locked_at", precision: nil
    t.datetime "failed_at", precision: nil
    t.string "locked_by"
    t.string "queue"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.string "cron"
    t.index %w[priority run_at], name: "delayed_jobs_priority"
  end

  create_table "events", force: :cascade do |t|
    t.integer "bookings_school_id"
    t.string "event_type", null: false
    t.integer "recordable_id"
    t.string "recordable_type"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "bookings_candidate_id"
    t.index %w[bookings_candidate_id], name: "index_events_on_bookings_candidate_id"
    t.index %w[bookings_school_id], name: "index_events_on_bookings_school_id"
  end

  create_table "feedbacks", force: :cascade do |t|
    t.string "type", null: false
    t.integer "reason_for_using_service", null: false
    t.text "reason_for_using_service_explanation"
    t.integer "rating", null: false
    t.text "improvements"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "urn"
    t.boolean "successful_visit"
    t.text "unsuccessful_visit_explanation"
    t.string "referrer"
  end

  create_table "roles", force: :cascade do |t|
    t.string "name"
    t.string "resource_type"
    t.bigint "resource_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[name resource_type resource_id], name: "index_roles_on_name_and_resource_type_and_resource_id"
    t.index %w[name], name: "index_roles_on_name"
    t.index %w[resource_type resource_id], name: "index_roles_on_resource"
  end

  create_table "schools_on_boarding_profile_subjects", force: :cascade do |t|
    t.bigint "schools_school_profile_id"
    t.bigint "bookings_subject_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index %w[bookings_subject_id], name: "index_profile_subjects_on_school_profile_i"
    t.index %w[schools_school_profile_id bookings_subject_id], name: "index_profile_subjects_school_profile_id_and_subject_id", unique: true
    t.index %w[schools_school_profile_id], name: "index_profile_subjects_on_school_profile_id"
  end

  create_table "schools_school_profiles", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "candidate_requirement_dbs_requirement"
    t.text "candidate_requirement_dbs_policy"
    t.boolean "candidate_requirement_requirements"
    t.text "candidate_requirement_requirements_details"
    t.boolean "fees_administration_fees"
    t.boolean "fees_dbs_fees"
    t.boolean "fees_other_fees"
    t.decimal "administration_fee_amount_pounds", precision: 6, scale: 2
    t.text "administration_fee_description"
    t.string "administration_fee_interval"
    t.text "administration_fee_payment_method"
    t.decimal "dbs_fee_amount_pounds", precision: 6, scale: 2
    t.text "dbs_fee_description"
    t.string "dbs_fee_interval", default: "One-off"
    t.text "dbs_fee_payment_method"
    t.decimal "other_fee_amount_pounds", precision: 6, scale: 2
    t.text "other_fee_description"
    t.string "other_fee_interval"
    t.text "other_fee_payment_method"
    t.boolean "phases_list_primary", default: false, null: false
    t.boolean "phases_list_secondary", default: false, null: false
    t.boolean "phases_list_college", default: false, null: false
    t.boolean "key_stage_list_early_years", default: false
    t.boolean "key_stage_list_key_stage_1", default: false
    t.boolean "key_stage_list_key_stage_2", default: false
    t.text "description_details"
    t.boolean "candidate_dress_code_business_dress", default: false
    t.boolean "candidate_dress_code_cover_up_tattoos", default: false
    t.boolean "candidate_dress_code_remove_piercings", default: false
    t.boolean "candidate_dress_code_smart_casual", default: false
    t.boolean "candidate_dress_code_other_dress_requirements", default: false
    t.string "candidate_dress_code_other_dress_requirements_detail"
    t.boolean "candidate_parking_information_parking_provided"
    t.string "candidate_parking_information_parking_details"
    t.string "candidate_parking_information_nearby_parking_details"
    t.boolean "candidate_experience_detail_disabled_facilities"
    t.string "candidate_experience_detail_disabled_facilities_details"
    t.string "candidate_experience_schedule_start_time"
    t.string "candidate_experience_schedule_end_time"
    t.boolean "candidate_experience_schedule_times_flexible"
    t.text "experience_outline_candidate_experience"
    t.boolean "teacher_training_provides_teacher_training"
    t.text "teacher_training_teacher_training_details"
    t.string "teacher_training_teacher_training_url"
    t.string "admin_contact_full_name"
    t.string "admin_contact_email"
    t.string "admin_contact_phone"
    t.integer "bookings_school_id", null: false
    t.boolean "phases_list_secondary_and_college", default: false, null: false
    t.boolean "confirmation_acceptance", default: false
    t.text "candidate_experience_schedule_times_flexible_details"
    t.string "admin_contact_email_secondary"
    t.boolean "administration_fee_step_completed", default: false
    t.boolean "dbs_fee_step_completed", default: false
    t.boolean "other_fee_step_completed", default: false
    t.boolean "dbs_requirement_requires_check"
    t.text "dbs_requirement_dbs_policy_details"
    t.text "dbs_requirement_no_dbs_policy_details"
    t.boolean "show_candidate_requirements_selection", default: false
    t.boolean "candidate_requirements_selection_on_teacher_training_course"
    t.boolean "candidate_requirements_selection_live_locally"
    t.integer "candidate_requirements_selection_maximum_distance_from_school"
    t.boolean "candidate_requirements_selection_other"
    t.text "candidate_requirements_selection_other_details"
    t.boolean "access_needs_support_supports_access_needs"
    t.boolean "candidate_requirements_selection_step_completed", default: false
    t.boolean "candidate_requirements_selection_not_on_another_training_course"
    t.boolean "candidate_requirements_selection_has_or_working_towards_degree"
    t.string "access_needs_detail_description"
    t.boolean "disability_confident_is_disability_confident"
    t.boolean "access_needs_policy_has_access_needs_policy"
    t.string "access_needs_policy_url"
    t.boolean "candidate_requirements_selection_provide_photo_identification"
    t.text "candidate_requirements_selection_photo_identification_details"
    t.string "dbs_requirement_dbs_policy_conditions"
    t.text "dbs_requirement_dbs_policy_details_inschool"
    t.boolean "candidate_dress_code_step_completed", default: false
    t.index %w[bookings_school_id], name: "index_schools_school_profiles_on_bookings_school_id"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.binary "key", null: false
    t.binary "value", null: false
    t.datetime "created_at", null: false
    t.bigint "key_hash", null: false
    t.integer "byte_size", null: false
    t.index %w[byte_size], name: "index_solid_cache_entries_on_byte_size"
    t.index %w[key_hash byte_size], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index %w[key_hash], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_batch_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "batch_id", null: false
    t.datetime "created_at", null: false
    t.index %w[batch_id], name: "index_solid_queue_batch_executions_on_batch_id"
    t.index %w[job_id], name: "index_solid_queue_batch_executions_on_job_id", unique: true
  end

  create_table "solid_queue_batches", force: :cascade do |t|
    t.string "active_job_batch_id"
    t.string "description"
    t.text "on_finish"
    t.text "on_success"
    t.text "on_failure"
    t.text "metadata"
    t.integer "total_jobs", default: 0, null: false
    t.integer "completed_jobs", default: 0, null: false
    t.integer "failed_jobs", default: 0, null: false
    t.datetime "enqueued_at"
    t.datetime "finished_at"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[active_job_batch_id], name: "index_solid_queue_batches_on_active_job_batch_id", unique: true
    t.index %w[finished_at], name: "index_solid_queue_batches_on_finished_at"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index %w[concurrency_key priority job_id], name: "index_solid_queue_blocked_executions_for_release"
    t.index %w[expires_at concurrency_key], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index %w[job_id], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index %w[job_id], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index %w[process_id job_id], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index %w[job_id], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "batch_id"
    t.index %w[active_job_id], name: "index_solid_queue_jobs_on_active_job_id"
    t.index %w[batch_id], name: "index_solid_queue_jobs_on_batch_id"
    t.index %w[class_name], name: "index_solid_queue_jobs_on_class_name"
    t.index %w[finished_at], name: "index_solid_queue_jobs_on_finished_at"
    t.index %w[queue_name finished_at], name: "index_solid_queue_jobs_for_filtering"
    t.index %w[scheduled_at finished_at], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index %w[queue_name], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index %w[last_heartbeat_at], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index %w[name supervisor_id], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index %w[supervisor_id], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index %w[job_id], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index %w[priority job_id], name: "index_solid_queue_poll_all"
    t.index %w[queue_name priority job_id], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index %w[job_id], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index %w[task_key run_at], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[key], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index %w[static], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index %w[job_id], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index %w[scheduled_at priority job_id], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[expires_at], name: "index_solid_queue_semaphores_on_expires_at"
    t.index %w[key value], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index %w[key], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "sub"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[sub], name: "index_users_on_sub", unique: true
  end

  create_table "users_roles", force: :cascade do |t|
    t.bigint "user_id"
    t.bigint "role_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[role_id], name: "index_users_roles_on_role_id"
    t.index %w[user_id role_id], name: "index_users_roles_on_user_id_and_role_id"
    t.index %w[user_id], name: "index_users_roles_on_user_id"
  end

  add_foreign_key "bookings_bookings", "bookings_placement_requests"
  add_foreign_key "bookings_bookings", "bookings_schools"
  add_foreign_key "bookings_bookings", "bookings_subjects"
  add_foreign_key "bookings_placement_date_subjects", "bookings_placement_dates"
  add_foreign_key "bookings_placement_date_subjects", "bookings_subjects"
  add_foreign_key "bookings_placement_dates", "bookings_schools"
  add_foreign_key "bookings_placement_request_cancellations", "bookings_placement_requests"
  add_foreign_key "bookings_placement_requests", "bookings_candidates", column: "candidate_id"
  add_foreign_key "bookings_placement_requests", "bookings_placement_dates"
  add_foreign_key "bookings_placement_requests", "bookings_schools"
  add_foreign_key "bookings_placement_requests", "bookings_subjects"
  add_foreign_key "bookings_profiles", "bookings_schools", column: "school_id"
  add_foreign_key "bookings_schools", "bookings_school_types"
  add_foreign_key "bookings_schools_phases", "bookings_phases"
  add_foreign_key "bookings_schools_phases", "bookings_schools"
  add_foreign_key "bookings_schools_subjects", "bookings_schools"
  add_foreign_key "bookings_schools_subjects", "bookings_subjects"
  add_foreign_key "candidate_registrations", "bookings_placement_dates"
  add_foreign_key "candidate_registrations", "bookings_placement_requests", column: "placement_request_id"
  add_foreign_key "candidate_registrations", "bookings_schools"
  add_foreign_key "candidate_registrations", "bookings_subjects"
  add_foreign_key "candidates_booking_feedbacks", "bookings_bookings"
  add_foreign_key "candidates_session_tokens", "bookings_candidates", column: "candidate_id"
  add_foreign_key "events", "bookings_candidates"
  add_foreign_key "events", "bookings_schools"
  add_foreign_key "schools_school_profiles", "bookings_schools"
  add_foreign_key "solid_queue_batch_executions", "solid_queue_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
end
