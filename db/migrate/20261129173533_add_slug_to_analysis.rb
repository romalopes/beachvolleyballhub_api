class AddSlugToAnalysis < ActiveRecord::Migration[8.1]
  def change
    add_column :analyses, :slug, :string
    add_index :analyses, :slug, unique: true
  end
end