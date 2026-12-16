# Directory classification and represented country (issue #288, Plan 1).
#
# Two nullable columns, added because the assessment in
# docs/IDENTITY_288_Organisation Directory Redesign found the existing model
# cannot answer the directory's two grouping questions:
#
# * `classification` — official / independent / other, nil = not classified yet.
#   `organisation_type` cannot separate "club under a federation" (official) from
#   "independent club", and a nil parent proves nothing either way (issue §3.3:
#   do not automatically classify every organisation with a nil parent as
#   independent).
# * `represented_country_code` — the country an organisation *represents*, which
#   is not necessarily where it is headquartered (FIVB is not a Swiss
#   organisation). Independent clubs do not need it: their country is derived
#   from the default location at serialization time.
#
# Both columns stay nullable: an unclassified record is valid, and the directory
# renders nil under "Other" rather than guessing. Country groups are frontend
# concepts — no country rows are created here.
class AddClassificationAndRepresentedCountryToOrganisations < ActiveRecord::Migration[8.1]
  # Federation types are governing bodies, so a federation root is official by
  # definition. Clubs/academies/schools/associations with no parent are left
  # unclassified — that call belongs to a human, not to this migration.
  OFFICIAL_TYPES = %w[
    international_federation
    national_federation
    state_federation
  ].freeze

  # National and state federations represent a country by definition, so their
  # default location's country is a safe starting value — pinned here so a later
  # location change cannot silently move the represented country (issue §4.3).
  # International federations get nothing: headquarters is not representation.
  COUNTRY_BACKFILL_TYPES = %w[national_federation state_federation].freeze

  def up
    add_column :organisations, :classification, :string
    add_column :organisations, :represented_country_code, :string, limit: 2

    # Same shape as the status constraint: the rule holds in the database, so a
    # rule that only holds in tests is impossible. nil stays legal.
    add_check_constraint :organisations,
                         "classification IS NULL OR classification IN ('official', 'independent', 'other')",
                         name: "organisations_classification"
    add_check_constraint :organisations,
                         "represented_country_code IS NULL OR represented_country_code ~ '^([A-Z]){2}$'",
                         name: "organisations_represented_country_code_iso_alpha_2"

    add_index :organisations, :classification
    add_index :organisations, :represented_country_code

    backfill_classification
    backfill_represented_country
  end

  def down
    remove_index :organisations, :represented_country_code
    remove_index :organisations, :classification
    remove_check_constraint :organisations, name: "organisations_represented_country_code_iso_alpha_2"
    remove_check_constraint :organisations, name: "organisations_classification"
    remove_column :organisations, :represented_country_code
    remove_column :organisations, :classification
  end

  private

  # The mapping strategy the issue asks to be documented (§5), applied in order:
  #
  #   1. A record sitting under a parent is part of the recorded genuine
  #      hierarchy — the parent link is the affiliation the data asserts.
  #   2. A federation root is a governing body — official by its type.
  #   3. Everything else stays nil. nil presents as "other" in the directory but
  #      is never written back, so no ambiguous record is silently classified.
  def backfill_classification
    execute <<~SQL.squish
      UPDATE organisations
      SET classification = 'official'
      WHERE parent_organisation_id IS NOT NULL
    SQL

    execute <<~SQL.squish
      UPDATE organisations
      SET classification = 'official'
      WHERE parent_organisation_id IS NULL
        AND organisation_type IN (#{OFFICIAL_TYPES.map { |type| "'#{type}'" }.join(", ")})
    SQL
  end

  def backfill_represented_country
    execute <<~SQL.squish
      UPDATE organisations
      SET represented_country_code = locations.country_code
      FROM locations
      WHERE organisations.default_location_id = locations.id
        AND organisations.parent_organisation_id IS NULL
        AND organisations.organisation_type IN (#{COUNTRY_BACKFILL_TYPES.map { |type| "'#{type}'" }.join(", ")})
        AND locations.country_code IS NOT NULL
    SQL
  end
end
