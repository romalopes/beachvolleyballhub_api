# Seeding file to create tournaments from beachvolleyballhub_tournaments_2026_2027.json
# Ensures organisations and locations exist (creating/approving if missing)
# Creates tournaments and reports what wasn't uploaded
# Run with:
#   bin/rails runner db/seeds/create_tournaments_2026_2027.rb

require 'json'

json_path = Rails.root.join('db', 'seeds', 'beachvolleyballhub_tournaments_2026_2027.json')
data = JSON.parse(File.read(json_path))
tournaments_data = data['tournaments'] || []

created_tournaments = []
failed_tournaments = []

# Step 1: Ensure locations exist and are approved (needed before tournaments)
loc_names = tournaments_data.map { |t| t['location_name'] }.uniq
loc_names.each do |loc_name|
  next if loc_name.blank?

  admin_area = case loc_name
               when /ACT|Canberra/ then 'ACT'
               when /NSW|Sydney/ then 'NSW'
               when /VIC|Melbourne/ then 'VIC'
               when /QLD|Brisbane/ then 'QLD'
               when /SA/ then 'SA'
               when /TAS/ then 'TAS'
               when /WA/ then 'WA'
               when /NT/ then 'NT'
               else 'NSW'
               end

  loc_type = case loc_name.downcase
             when /(beach|sand|shore)/i then 'beach'
             when /(venue|stadium|court)/i then 'sports_venue'
             when /(park)/i then 'park'
             else 'beach'
             end

  loc = Location.find_or_create_by!(name: loc_name) do |l|
    l.location_type = loc_type
    l.status = 'active'
    l.verification_status = 'verified'
    l.geocoding_status = 'resolved'
    l.country_code = 'AU'
    l.formatted_address = loc_name
    l.locality = loc_name
    l.administrative_area = admin_area
    l.timezone = case loc_name
                 when /Sydney|New South Wales/ then 'Australia/Sydney'
                 when /Melbourne|Victoria/ then 'Australia/Melbourne'
                 when /Brisbane|Queensland/ then 'Australia/Brisbane'
                 when /Adelaide|South Australia/ then 'Australia/Adelaide'
                 when /Perth|Western Australia/ then 'Australia/Perth'
                 when /Hobart|Tasmania/ then 'Australia/Hobart'
                 else 'Australia/Sydney'
                 end
    l.latitude = nil
    l.longitude = nil
    l.source = 'seed'
    l.verified_at = Time.current
  end
end

# Step 2: Create tournaments (organisations are found/created per-tournament)
tournaments_data.each do |t|
  org_data = t['organisation']
  org_name = org_data['name']
  org_acronym = org_data['acronym']
  loc_name = t['location_name']

  loc = Location.find_by(name: loc_name)

  puts "Processing tournament: #{t['name']} (Organisation: #{org_name}, Location: #{loc_name})"
  puts "Location found: #{loc.present? ? loc.name : 'Not found'}"
  next unless loc

  division_scheme = t['division_scheme'] || 'letter'

  # Find or create organisation:
  # 1. Try exact name match first
  # 2. If not found and the provided name looks like an acronym (short, uppercase), try acronym match
  # 3. If still not found, try the explicit acronym field if present in JSON
  # 4. If still not found, create new
  org = Organisation.find_by(name: org_name)

  # Check if org_name looks like an acronym (e.g., "NBVA", "VNSW", "CBVA")
  # and try to find by acronym if name lookup failed
  looks_like_acronym = org_name.present? && org_name.length <= 6 && org_name.upcase == org_name
  if org.nil? && looks_like_acronym
    org = Organisation.find_by(acronym: org_name)
  end

  # Also try the explicit acronym field if present in JSON
  if org.nil? && org_acronym.present?
    org = Organisation.find_by(acronym: org_acronym)
  end

  if org.nil?
    # Create new organisation - use the name from JSON, but if it looks like an acronym,
    # we still use it as the name (the JSON source may not have full names)
    org = Organisation.create!(
      name: org_name,
      acronym: org_acronym,
      organisation_type: 'state_federation',
      description: "Organisation for #{org_name} beach volleyball tournaments",
      status: 'active'
    )
  elsif org_acronym.present? && org.acronym.blank?
    # Update existing organisation with acronym if missing
    org.update!(acronym: org_acronym)
  end
  puts "Organisation found: #{org.name} (acronym: #{org.acronym})"

  begin
    tournament = Tournament.create!(
      name: t['name'],
      organisation: org,
      location: loc,
      scope: t['scope'] || 'state',
      division_scheme: division_scheme,
      starts_at: t['starts_at'],
      ends_at: t['ends_at'],
      timezone: t['timezone'] || 'Australia/Sydney',
      publication_state: t['publication_state'] || 'active',
      website_url: t['website_url'],
      all_day: t['all_day'] || false,
      description: t['description'],
      created_by_account: Account.first
    )
    created_tournaments << t['name']
  rescue => e
    failed_tournaments << { name: t['name'], error: e.message, class: e.class.name }
  end
end

# Step 3: Report
puts "Created: #{created_tournaments.size}/#{tournaments_data.size}"
failed_tournaments.map { |f| puts "Failed to create tournament '#{f[:name]}': #{f[:error]} (#{f[:class]})" }
puts "Organisations ensured: #{Organisation.where(name: tournaments_data.map { |t| t['organisation']['name'] }.uniq).count}"
puts "Locations ensured and approved: #{loc_names.size}"
puts "=== TOURNAMENT SEEDING COMPLETE ==="