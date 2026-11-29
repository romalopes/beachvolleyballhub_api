class AddSlugToTrainingSeries < ActiveRecord::Migration[8.1]
  def change
    add_column :training_series, :slug, :string
    add_index :training_series, :slug, unique: true
  end
end