class CreateProfilePhotos < ActiveRecord::Migration[8.1]
  def change
    create_table :profile_photos do |t|
      t.references :account_profile, null: false, foreign_key: true
      t.string :caption
      t.date :taken_on
      t.string :visibility, null: false, default: "private"
      t.integer :position, null: false, default: 0
      t.boolean :featured, null: false, default: false
      t.timestamps
    end

    add_check_constraint :profile_photos,
      "visibility IN ('public','private')", name: "profile_photos_visibility"
    add_check_constraint :profile_photos,
      "position >= 0", name: "profile_photos_position_non_negative"
    add_index :profile_photos, %i[account_profile_id visibility position],
      name: "index_profile_photos_public_gallery"
    add_index :profile_photos, :account_profile_id, unique: true, where: "featured",
      name: "index_profile_photos_one_featured"
  end
end
