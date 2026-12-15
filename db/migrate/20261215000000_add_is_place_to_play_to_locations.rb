class AddIsPlaceToPlayToLocations < ActiveRecord::Migration[8.1]
  def change
    add_column :locations, :is_place_to_play, :boolean, default: false, null: false
  end
end
