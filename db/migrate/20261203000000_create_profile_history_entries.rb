class CreateProfileHistoryEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :profile_history_entries do |t|
      t.references :player_profile, foreign_key: true
      t.references :coach_profile,  foreign_key: true
      t.references :organisation,   foreign_key: true
      t.string :kind,     null: false
      t.string :source,   null: false, default: "self_reported"
      t.string :title,    null: false
      t.string :partner_name
      t.string :result
      t.string :division_label
      t.date   :starts_on
      t.date   :ends_on
      t.integer :position,   null: false, default: 0
      t.text   :notes
      t.string :visibility, null: false, default: "private"
      t.timestamps
    end

    add_check_constraint :profile_history_entries,
      "kind IN ('tournament','team','partnership','organisation','achievement','training','qualification','upcoming','experience')",
      name: "profile_history_entries_kind"
    add_check_constraint :profile_history_entries,
      "source = 'self_reported'",
      name: "profile_history_entries_source"
    add_check_constraint :profile_history_entries,
      "visibility IN ('public','private')",
      name: "profile_history_entries_visibility"
    add_check_constraint :profile_history_entries,
      "(player_profile_id IS NOT NULL) <> (coach_profile_id IS NOT NULL)",
      name: "profile_history_entries_one_owner"

    add_index :profile_history_entries, %i[player_profile_id kind]
    add_index :profile_history_entries, %i[coach_profile_id kind]
    add_index :profile_history_entries, %i[player_profile_id coach_profile_id]
  end
end