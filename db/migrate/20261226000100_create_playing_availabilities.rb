class CreatePlayingAvailabilities < ActiveRecord::Migration[8.1]
  def change
    # One member's availability for one slot of one Playing Schedule, keyed on
    # the participating Account (approved decision — participation is a
    # logged-account concern; accountless player records do not appear here).
    #
    # A slot is identified by the schedule-local calendar date plus the UTC
    # instant the slot starts. Daylight-saving transitions therefore change the
    # stored instants per date but never the local slot a member meant, and the
    # unique index keeps one row per account per slot no matter how the write
    # races.
    create_table :playing_availabilities do |t|
      t.references :playing_schedule, null: false, foreign_key: true
      t.references :account, null: false, foreign_key: true

      t.date :slot_date, null: false
      t.timestamptz :starts_at, null: false
      t.timestamptz :ends_at, null: false

      t.timestamps
    end

    # The real guard against a duplicate submission — the model validation only
    # reports it nicely. Deliberately across all timestamps: availability rows
    # are state, not history, and a re-marked slot replaces rather than stacks.
    add_index :playing_availabilities,
              [ :playing_schedule_id, :account_id, :slot_date, :starts_at ],
              unique: true,
              name: "index_playing_availabilities_on_slot_per_account"

    # Weekly reads fetch one schedule's week in one range scan.
    add_index :playing_availabilities, [ :playing_schedule_id, :slot_date ],
              name: "index_playing_availabilities_on_schedule_and_date"

    # Removing the last record frees a participant place immediately; this index
    # keeps the per-account withdrawal and participant checks cheap.
    add_index :playing_availabilities, [ :account_id, :playing_schedule_id ],
              name: "index_playing_availabilities_on_account_and_schedule"
  end
end
