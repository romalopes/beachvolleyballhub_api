class CreatePlayingSchedules < ActiveRecord::Migration[8.1]
  def change
    # A shared weekly availability timetable (IDENTITY-293, Playing Availability
    # in Groups). Owned by exactly one Group or one Organisation — never both,
    # never neither — which the check constraint below makes a database fact
    # rather than a promise. Availability itself lives in
    # `playing_availabilities`, keyed on the participating Account.
    create_table :playing_schedules do |t|
      t.references :group, foreign_key: true
      t.references :organisation, foreign_key: true
      # Who recorded the schedule. Audit/management context; capability checks
      # read eligibility and management the same way Group and Organisation do.
      t.references :created_by_account, null: false, foreign_key: { to_table: :accounts }

      t.string :title, null: false
      t.text :description
      # Same vocabulary reasoning as Group: a lifecycle label, queryable in one
      # place, guarded by a check constraint rather than only a validation.
      t.string :status, default: "open", null: false

      # The grid is derived from these settings; stored instants are UTC.
      t.integer :slot_minutes, default: 60, null: false
      t.time :window_starts_at, default: "07:00", null: false
      t.time :window_ends_at, default: "23:00", null: false
      t.date :starts_on, null: false
      t.date :open_until_date
      # Optional participant cap. Blank means unlimited; the API — not any
      # client — is the enforcement point (plan §4.4).
      t.integer :max_participants
      t.string :timezone, default: "UTC", null: false

      t.timestamps
    end

    add_index :playing_schedules, :status
    add_index :playing_schedules, :starts_on

    # Exactly one owner: a Group or an Organisation.
    add_check_constraint :playing_schedules,
                         "(group_id IS NOT NULL AND organisation_id IS NULL) OR " \
                         "(group_id IS NULL AND organisation_id IS NOT NULL)",
                         name: "playing_schedules_single_owner"

    add_check_constraint :playing_schedules,
                         "status::text = ANY (ARRAY['open'::character varying::text, 'closed'::character varying::text])",
                         name: "playing_schedules_status"

    # A cap of zero would make "unlimited" indistinguishable from "full".
    add_check_constraint :playing_schedules,
                         "max_participants IS NULL OR max_participants > 0",
                         name: "playing_schedules_max_participants_positive"

    add_check_constraint :playing_schedules,
                         "slot_minutes > 0",
                         name: "playing_schedules_slot_minutes_positive"
  end
end
