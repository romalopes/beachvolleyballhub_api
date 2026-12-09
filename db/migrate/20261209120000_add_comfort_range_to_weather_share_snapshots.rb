class AddComfortRangeToWeatherShareSnapshots < ActiveRecord::Migration[8.1]
  def change
    add_column :weather_share_snapshots,
               :volleyball_outside_comfort_range,
               :boolean,
               default: false,
               null: false
    add_column :weather_share_snapshots,
               :volleyball_comfort_range_violations,
               :jsonb,
               default: [],
               null: false
  end
end
