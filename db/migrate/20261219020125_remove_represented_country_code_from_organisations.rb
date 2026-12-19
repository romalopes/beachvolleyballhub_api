class RemoveRepresentedCountryCodeFromOrganisations < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :organisations, name: "organisations_represented_country_code_iso_alpha_2"
    remove_index :organisations, :represented_country_code
    remove_column :organisations, :represented_country_code, :string
  end
end
