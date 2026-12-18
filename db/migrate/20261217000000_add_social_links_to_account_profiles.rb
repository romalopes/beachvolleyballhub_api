class AddSocialLinksToAccountProfiles < ActiveRecord::Migration[8.1]
  def change
    add_column :account_profiles, :social_links, :jsonb, default: {}, null: false
  end
end