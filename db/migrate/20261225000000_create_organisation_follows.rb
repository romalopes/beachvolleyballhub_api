class CreateOrganisationFollows < ActiveRecord::Migration[8.1]
  def change
    # A lightweight bookmark: an Account that wants an Organisation on its
    # watchlist without belonging to it. Following is not membership — it grants
    # no role, no visibility and no notifications — and unfollowing deletes the
    # row outright, so unlike memberships there is no history to preserve.
    create_table :organisation_follows do |t|
      t.references :account, null: false, foreign_key: true
      t.references :organisation, null: false, foreign_key: true
      t.timestamps
    end

    # One follow per account per organisation. The index is the real guard
    # against a double-click race; the model validation only reports it nicely.
    add_index :organisation_follows, [ :account_id, :organisation_id ], unique: true
  end
end