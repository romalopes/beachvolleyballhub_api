class AddSlugToTrainingSessions < ActiveRecord::Migration[8.1]
  def change
    add_column :training_sessions, :slug, :string
    add_index :training_sessions, :slug, unique: true
  end
end