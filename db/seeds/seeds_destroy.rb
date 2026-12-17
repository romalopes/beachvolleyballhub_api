# Destroy all application records while preserving the database schema.
# Run with:
#   bin/rails runner db/seeds/seeds_destroy.rb
#
# A single TRUNCATE statement clears every table in one go, so foreign keys —
# including RESTRICT ones such as coach_profiles → accounts — cannot block the
# wipe, and the wipe needs no superuser privileges (unlike the
# DISABLE TRIGGER ALL approach Rails' disable_referential_integrity uses).
# RESTART IDENTITY resets sequences for the seeds that follow.

connection = ActiveRecord::Base.connection
Rails.application.eager_load!

tables = ApplicationRecord.descendants
                           .reject(&:abstract_class?)
                           .select(&:table_exists?)
                           .map(&:table_name)
                           .uniq

deleted_records = tables.sum do |table|
  connection.select_value(
    "SELECT COUNT(*) FROM #{connection.quote_table_name(table)}"
  ).to_i
end

puts "Truncating #{tables.size} application tables..."
connection.execute(
  "TRUNCATE TABLE #{tables.map { |t| connection.quote_table_name(t) }.join(', ')} RESTART IDENTITY CASCADE"
)

puts "Destroyed #{deleted_records} records from #{tables.size} application tables."
