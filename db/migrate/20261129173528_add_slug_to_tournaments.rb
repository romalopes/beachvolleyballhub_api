class AddSlugToTournaments < ActiveRecord::Migration[8.1]
  def change
    # Ensure the slug column exists, then add a unique index
    add_column :tournaments, :slug, :string
    add_index :tournaments, :slug, unique: true
  end
end