class CreateCandidatesRegistrationDrafts < ActiveRecord::Migration[8.1]
  def change
    create_table :candidates_registration_drafts do |t|
      t.string :uuid, null: false
      t.integer :urn, null: false
      t.jsonb :data, null: false, default: {}
      t.string :status, null: false, default: 'draft'
      t.datetime :expires_at, null: false

      t.timestamps
    end

    add_index :candidates_registration_drafts, :uuid, unique: true
    add_index :candidates_registration_drafts, :expires_at
  end
end
