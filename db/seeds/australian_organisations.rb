# Idempotent seed for the main beach volleyball organisations of Australia,
# including a few unofficial/community groups.
#
# Run with:
#   bin/rails runner db/seeds/australian_organisations.rb
#
# Locations are loaded from locations_australian_beaches.rb. They are
# created as active + verified so they satisfy
# OrganisationLocation#location_is_selectable (must be selectable).
# Verification provenance is supplied via `source: "seed"` so no account
# is required.

# Load locations first
require_relative 'locations_australian_beaches'

# Build locations hash from the seeded locations
# locations = {}
# Location.where(name: [
#   "Coogee Beach", "Manly Beach", "Maroubra Beach", "Bondi Beach",
#   "Tamarama Beach", "Clovelly Beach", "Brighton Le Sands Beach",
#   "Blacktown City Beach", "St Kilda Beach", "Surfers Paradise Beach",
#   "Cottesloe Beach", "Nobbys Beach", "Newcastle Beach",
#   "South City Beach", "Lyneham Beach Volleyball Centre",
#   "South Melbourne Beach"
# ]).each { |loc| locations[loc.name] = loc }

# ---------------------------------------------------------------------------
# Organisations
# ---------------------------------------------------------------------------

org_data = [
  {
    name: "Fédération Internationale de Volleyball",
    acronym: "FIVB",
    classification: "official",
    organisation_type: "international_federation",
    description: "The world governing body for volleyball and beach volleyball, organiser of the Beach Pro Tour (Beach Elite and Beach World Series events).",
    website: "https://www.fivb.com",
  },
  {
    name: "Volleyball Australia",
    acronym: "VA",
    classification: "official",
    organisation_type: "national_federation",
    description: "The national governing body for volleyball in Australia, organiser of the Australian Beach Volleyball Tour (ABVT).",
    website: "https://volleyball.org.au",
    parent_name: "Fédération Internationale de Volleyball",
  },
  {
    name: "Volleyball ACT",
    acronym: "VACT",
    classification: "official",
    organisation_type: "state_federation",
    description: "The state body for the Australian Capital Territory, governing beach volleyball across the territory.",
    website: "https://www.volleyballact.com.au/",
    parent_name: "Volleyball Australia",
  },
  {
    name: "Canberra Beach Volley",
    acronym: "CBR",
    classification: "official",
    organisation_type: "association",
    description: "Canberra's beach volleyball association, running the ACT Beach Series at Lyneham Beach Volleyball Centre.",
    location_name: "Lyneham Beach Volleyball Centre",
    website: "https://www.cbr-beach-volley.net/",
    parent_name: "Volleyball ACT",
  },
  {
    name: "Volleyball NSW",
    acronym: "VNSW",
    classification: "official",
    organisation_type: "state_federation",
    description: "The state body for New South Wales, governing beach volleyball across the state.",
    website: "https://www.volleyballnsw.com.au/",
    parent_name: "Volleyball Australia"
  },
  {
    name: "Coogee Beach Volleyball Association",
    acronym: "CBVA",
    classification: "official",
    organisation_type: "association",
    description: "Community beach volleyball association based at Coogee Beach, Sydney.",
    location_name: "Coogee Beach",
    website: "https://cbva.org.au",
    parent_name: "Volleyball NSW",
  },
  {
    name: "Northern Beaches Volleyball Association",
    acronym: "NBVA",
    classification: "official",
    organisation_type: "association",
    description: "Association serving the northern beaches region, based at Manly Beach.",
    location_name: "Manly Beach",
    website: "https://nbva.org.au",
    parent_name: "Volleyball NSW",
  },
  {
    name: "Beachvolleyball.com.au (Maroubra)",
    acronym: "BVC-MB",
    classification: "independent",
    organisation_type: "club",
    description: "Commercial beach volleyball operation at Maroubra Beach.",
    location_name: "Maroubra Beach",
    website: "https://beachvolleyball.com.au",
  },
  {
    name: "BeachVolleyball.com (Manly)",
    acronym: "BVC-MN",
    classification: "independent",
    organisation_type: "club",
    description: "Commercial beach volleyball operation at Manly Beach.",
    location_name: "Manly Beach",
    website: "https://beachvolleyball.com.au",
  },
  {
    name: "Brighton Beach Volleyball Association",
    acronym: "BBVA",
    organisation_type: "club",
    classification: "official",
    description: "Association serving the Brighton region, based at Brighton Le Sands Beach.",
    location_name: "Brighton Le Sands Beach",
    website: "https://bbva.org.au",
    parent_name: "Volleyball NSW",
  },
  {
    name: "Beach Volleyball in Bondi",
    acronym: "BVB",
    classification: "independent",
    organisation_type: "other",
    description: "Unofficial community group running casual games at Bondi Beach.",
    location_name: "Bondi Beach",
    website: nil,
  },
  {
    name: "Beach Volleyball in Clovelly",
    acronym: "CVB",
    classification: "independent",
    organisation_type: "other",
    description: "Unofficial community group running casual games at Clovelly Beach.",
    location_name: "Clovelly Beach",
    website: nil,
  },
  {
    name: "Beach Volleyball in Tamarama",
    acronym: "TVB",
    classification: "independent",
    organisation_type: "other",
    description: "Unofficial community group running casual games at Tamarama Beach.",
    location_name: "Tamarama Beach",
    website: nil,
  },
  {
    name: "Blacktown City Beach Volleyball",
    acronym: "BCBV",
    classification: "official",
    organisation_type: "club",
    description: "Dedicated beach volleyball club operating courts in Sydney's western suburbs.",
    location_name: "Blacktown City Beach",
    website: nil,
    parent_name: "Volleyball NSW",
  },
  {
    name: "Volleyball Victoria",
    acronym: "VV",
    classification: "official",
    organisation_type: "state_federation",
    description: "The state body for Victoria, governing beach volleyball across the state.",
    website: "https://www.volleyballvictoria.org.au",
    parent_name: "Volleyball Australia"
  },
  {
    name: "Vic Beach",
    acronym: "VB",
    classification: "official",
    organisation_type: "club",
    description: "Victoria's premier beach volleyball club, based at St Kilda Beach in Melbourne.",
    location_name: "St Kilda Beach",
    website: "https://vicbeach.com.au/",
    parent_name: "Volleyball Victoria",
  },
  {
    name: "Volleyball Queensland",
    acronym: "VQ",
    classification: "official",
    organisation_type: "state_federation",
    description: "The state body for Queensland, governing beach volleyball across the state.",
    website: "https://vq.org.au/",
    parent_name: "Volleyball Australia"
  },
  {
    name: "Beach Volleyball Gold Coast",
    acronym: "BVGC",
    classification: "official",
    organisation_type: "club",
    description: "Queensland's leading beach volleyball club, based at Surfers Paradise Beach on the Gold Coast.",
    location_name: "Surfers Paradise Beach",
    website: "https://beachvolleyballgoldcoast.com/",
    parent_name: "Volleyball Queensland",
  },
  {
    name: "Volleyball WA",
    acronym: "VWA",
    classification: "official",
    organisation_type: "state_federation",
    description: "The state body for Western Australia, governing beach volleyball across the state.",
    website: "https://volleyballwa.com.au/",
    parent_name: "Volleyball Australia"
  },
  {
    name: "Volleyball SA",
    acronym: "VSA",
    classification: "official",
    organisation_type: "state_federation",
    description: "The state body for South Australia, governing beach volleyball across the state.",
    website: "https://www.volleyballsa.com.au/",
    parent_name: "Volleyball Australia"
  },
  {
    name: "Volleyball Tasmania",
    acronym: "VTA",
    classification: "official",
    organisation_type: "state_federation",
    description: "The state body for Tasmania, governing beach volleyball across the state.",
    website: "https://www.volleyballtasmania.com.au/",
    parent_name: "Volleyball Australia"
  },
  {
    name: "Hub Beach Volleyball",
    acronym: "HBV",
    classification: "official",
    organisation_type: "club",
    description: "Perth's dedicated beach volleyball club, based at Cottesloe Beach in Western Australia.",
    location_name: "Cottesloe Beach",
    website: "https://hubvolleyball.com.au/",
    parent_name: "Volleyball WA",
  },
  {
    name: "Hub Beach Volleyball",
    acronym: "HBV",
    classification: "official",
    organisation_type: "club",
    description: "Perth's dedicated beach volleyball club, based at Cottesloe Beach in Western Australia.",
    location_name: "Cottesloe Beach",
    website: "https://hubvolleyball.com.au/",
    parent_name: "Volleyball WA",
  },
  {
    name: "Sydney University Beach Volleyball Club",
    acronym: "SUBC",
    classification: "official",
    organisation_type: "club",
    description: "University beach volleyball club based at various Sydney beaches.",
    location_name: "Manly Beach",
    website: "https://sunc.org.au/beach-volleyball",
    parent_name: "Volleyball NSW",
  },
  {
    name: "Melbourne University Beach Volleyball Club",
    acronym: "MUVC",
    classification: "official",
    organisation_type: "club",
    description: "Melbourne university beach volleyball club, training at St Kilda and Brighton beaches.",
    location_name: "St Kilda Beach",
    website: "https://mubs.com.au/",
    parent_name: "Volleyball Victoria",
  },
  {
    name: "Gold Coast University Beach Volleyball",
    acronym: "GCUVB",
    classification: "official",
    organisation_type: "club",
    description: "University beach volleyball club representing Gold Coast students.",
    location_name: "Surfers Paradise Beach",
    website: "https://gcubvolleyball.com/",
    parent_name: "Volleyball Queensland",
  },
  {
    name: "Hunter Volleyball Inc.",
    acronym: "HVB",
    classification: "official",
    organisation_type: "association",
    description: "Community beach volleyball organisation running year-round programs and social tournaments at Nobbys and Newcastle beaches. Hosts annual Australia Day competition (30+ years), Halloween, and Christmas events.",
    location_name: "Nobbys Beach",
    website: "https://www.huntervolleyball.com.au",
    parent_name: "Volleyball NSW",
  },
  {
    name: "Fleurieu Beach Volleyball",
    acronym: "FBV",
    classification: "independent",
    organisation_type: "club",
    description: "Dedicated beach volleyball - Social games, court bookings, leagues and training.",
    website: "fleurieuubeachvolleyball.com.au",
    location_name: "Victor Harbor",
  },
  {
    name: "Quicksand Beach Volleyball Community",
    acronym: "QBC",
    classification: "independent",
    organisation_type: "club",
    description: "Dedicated beach volleyball - Social competitions, junior and adult development, training and tournaments. Re-established in 2020.",
    website: "quicksand.org.au",
    location_name: "Glenelg",
  },
  {
    name: "Volleyball Tasmania",
    acronym: "VTA",
    classification: "official",
    organisation_type: "state_federation",
    description: "The state body for Tasmania, governing beach volleyball across the state.",
    website: "https://www.volleyballtasmania.com.au/",
    parent_name: "Volleyball Australia"
  },
  {
    name: "Volleyball Tasmania",
    acronym: "VTA",
    classification: "official",
    organisation_type: "state_federation",
    description: "The state body for Tasmania, governing beach volleyball across the state.",
    website: "https://www.volleyballtasmania.com.au/",
    parent_name: "Volleyball Australia"
  },
].freeze

organisations = {}
org_data.each do |attrs|
  loc_name = attrs.delete(:location_name)
  parent_name = attrs.delete(:parent_name)
  attrs[:represented_country_code] = "AU" if attrs[:acronym] != "FIVB"
  # Also set the FK for the new association
  if attrs[:represented_country_code].present?
    country = Country.find_by(code: attrs[:represented_country_code])
    attrs[:represented_country_id] = country.id if country
  end
  org = Organisation.find_or_create_by!(name: attrs[:name]) do |o|
    o.acronym = attrs[:acronym]
    o.organisation_type = attrs[:organisation_type]
    o.description = attrs[:description]
    o.classification = attrs[:classification]
    o.represented_country_code = attrs[:represented_country_code]
    o.represented_country_id = attrs[:represented_country_id]
    o.status = "active"
    o.website = attrs[:website]
  end
  org.update!(
    acronym: attrs[:acronym],
    organisation_type: attrs[:organisation_type],
    description: attrs[:description],
    classification: attrs[:classification],
    represented_country_code: attrs[:represented_country_code],
    represented_country_id: attrs[:represented_country_id],
    website: attrs[:website],
  )
  organisations[attrs[:name]] = { org: org, parent_name: parent_name, location_name: loc_name }
end

# Set parent_organisation for organisations that have a parent
organisations.each do |name, data|
  next if data[:parent_name].nil?
  parent = organisations.fetch(data[:parent_name])[:org]
  data[:org].update!(parent_organisation: parent) if data[:org].parent_organisation_id.nil?
end

puts "Seeded #{organisations.size} organisations"

# ---------------------------------------------------------------------------
# Link organisations to their locations
# ---------------------------------------------------------------------------

organisations.each do |name, data|
  next if data[:location_name].nil?
  org = data[:org]
  # loc = locations.fetch(data[:location_name])
  loc = Location.find_by(name: data[:location_name])

  OrganisationLocation.find_or_create_by!(organisation: org, location: loc)

  # Set the default location on first-run only if not already set
  org.update!(default_location: loc) if org.default_location_id.nil?
end

puts "Linked #{organisations.count { |_, d| d[:location_name] }} organisations to their locations"

# Additional location links for organisations with multiple beaches
hunter = Organisation.find_by(name: "Hunter Volleyball Inc.")
if hunter
  [ "Newcastle Beach" ].each do |loc_name|
    loc = Location.find_by(name: loc_name)
    next unless loc
    OrganisationLocation.find_or_create_by!(organisation: hunter, location: loc)
  end
end

melbourne_uni = Organisation.find_by(name: "Melbourne University Beach Volleyball Club")
if melbourne_uni
  [ "Brighton Le Sands Beach" ].each do |loc_name|
    loc = Location.find_by(name: loc_name)
    next unless loc
    OrganisationLocation.find_or_create_by!(organisation: melbourne_uni, location: loc)
  end
end

puts "Australian organisations seeding complete"