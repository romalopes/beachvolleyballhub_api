class AddSlugToCourts < ActiveRecord::Migration[8.1]
  def change
    add_column :courts, :slug, :string
    add_index :courts, :slug, unique: true
  end
end