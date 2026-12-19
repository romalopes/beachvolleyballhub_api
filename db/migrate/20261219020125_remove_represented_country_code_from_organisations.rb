class RemoveRepresentedCountryCodeFromOrganisations < ActiveRecord::Migration[8.1]
  def change
    remove_column :organisations, :represented_country_code, :string
  end
end
