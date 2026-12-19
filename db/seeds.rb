# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).

# Destroy all application records while preserving the database schema.
load Rails.root.join("db/seeds/seeds_destroy.rb")

# Reset sequences to the current maximum primary key after importing explicit IDs.
# Run with: bin/rails runner db/seeds/reset_pk_sequences.rb
load Rails.root.join("db/seeds/reset_pk_sequences.rb")

# Seed Roles (idempotent)
load Rails.root.join("db/seeds/roles.rb")

# Seed all countries (ISO 3166-1 with is_bvb_country flag).
# Must run before australian_organisations.rb which references country codes.
load Rails.root.join("db/seeds/countries.rb")

# Create the five requested accounts.
load Rails.root.join("db/seeds/seeds_create_accounts.rb")

# Seed Disciplines, Skills and Drills
load Rails.root.join("db/seeds/disciplines_skills_drills.rb")

# Seed Video Categories and Video Tags
load Rails.root.join("db/seeds/video_categories_tags.rb")

# Seed Analysis Packages (IDENTITY-265)
load Rails.root.join("db/seeds/analysis_packages.rb")

# Seed Assessment Definitions exported from the database
load Rails.root.join("db/seeds/assessment_definitions.rb")

# Subscription plans and feature catalogue (IDENTITY-116). Idempotent: see the
# file for the rules on what a reseed will and will not overwrite.
load Rails.root.join("db/seeds/subscriptions.rb")

# venues sourced from tournament data and known volleyball hubs.
load Rails.root.join("db/seeds/locations_australian_beaches.rb")

# Australian beach volleyball organisations and their beach locations.
load Rails.root.join("db/seeds/australian_organisations.rb")

# Creates tournaments and reports what wasn't uploaded
load Rails.root.join("db/seeds/create_tournaments_2026_2027.rb")


puts "Seeding complete"
