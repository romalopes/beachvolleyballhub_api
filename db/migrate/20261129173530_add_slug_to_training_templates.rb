class AddSlugToTrainingTemplates < ActiveRecord::Migration[8.1]
  def change
    add_column :training_templates, :slug, :string
    add_index :training_templates, :slug, unique: true
  end
end