require "test_helper"

class Api::V1::LocationsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @admin = users(:two)
    @admin.add_role(:admin) unless @admin.admin?
    @player = users(:one)
    @player.add_role(:player) unless @player.player?
    @verified = Location.create!(
      name: "Coogee Beach",
      verification_status: "verified",
      verified_at: Time.current,
      source: "test",
      latitude: -33.9205,
      longitude: 151.2552,
      is_place_to_play: false
    )
  end

  test "ordinary users list only verified active locations" do
    Location.create!(name: "Pending Beach")
    sign_in_as(@player)

    get api_v1_locations_path

    assert_response :success
    assert_equal [ @verified.id ],
                 response.parsed_body.fetch("locations").map { |row| row.fetch("id") }
  end

  test "ordinary users list their own active proposals but not another account's" do
    account_player = users(:five)
    account_player.add_role(:player) unless account_player.player?
    own = Location.create!(name: "My Pending Beach", proposed_by_account: account_player.account)
    Location.create!(name: "Other Pending Beach", proposed_by_account: accounts(:two))
    sign_in_as(account_player)

    get api_v1_locations_path

    assert_response :success
    ids = response.parsed_body.fetch("locations").map { |row| row.fetch("id") }
    assert_includes ids, @verified.id
    assert_includes ids, own.id
    assert_equal 2, ids.length
  end

  test "ordinary users can show only their own proposal" do
    account_player = users(:five)
    account_player.add_role(:player) unless account_player.player?
    own = Location.create!(name: "My Pending Beach", proposed_by_account: account_player.account)
    other = Location.create!(name: "Other Pending Beach", proposed_by_account: accounts(:two))
    sign_in_as(account_player)

    get api_v1_location_path(own)
    assert_response :success

    get api_v1_location_path(other)
    assert_response :not_found
  end

  test "locations can be shown by slug and include the slug in the payload" do
    sign_in_as(@player)

    get api_v1_location_path(@verified.slug)

    assert_response :success
    assert_equal @verified.id, response.parsed_body.dig("location", "id")
    assert_equal "coogee-beach", response.parsed_body.dig("location", "slug")
  end

  test "location detail includes organisations linked through organisation_locations" do
    club = organisations(:sydney_club)
    club.organisation_locations.create!(location: @verified)
    archived = Organisation.create!(name: "Archived Linked Club", status: "archived")
    archived.organisation_locations.create!(location: @verified)
    sign_in_as(@player)

    get api_v1_location_path(@verified)

    assert_response :success
    rows = response.parsed_body.dig("location").fetch("organisations")
    # Archived organisations are left out of the directory list; the active one stays.
    assert_equal [ club.id ], rows.map { |row| row.fetch("id") }
    assert_equal club.name, rows.first.fetch("name")
    assert_equal club.slug, rows.first.fetch("slug")
    assert_nil rows.first.fetch("acronym")
  end

  test "location detail flags organisations that use the venue as their default" do
    club = organisations(:sydney_club)
    club.organisation_locations.create!(location: @verified)
    club.update!(default_location: @verified)
    sign_in_as(@player)

    get api_v1_location_path(@verified)

    assert_response :success
    defaults = response.parsed_body.dig("location").fetch("default_organisations")
    assert_equal [ club.id ], defaults.map { |row| row.fetch("id") }
  end

  test "authenticated users can propose but cannot set coordinates" do
    sign_in_as(@player)

    post api_v1_locations_path, params: {
      location: { name: "New Beach", latitude: -33.1, longitude: 151.1 }
    }

    assert_response :created
    location = Location.find(response.parsed_body.dig("location", "id"))
    assert_equal "proposed", location.verification_status
    assert_nil location.latitude
  end

  test "an officer's proposal is linked to the organisation and listed for its members" do
    club = organisations(:sydney_club)
    sign_in_as(users(:six)) # owner of the Sydney club, without site oversight

    post api_v1_locations_path, params: {
      location: { name: "Club's New Beach", location_type: "beach", organisation_id: club.id }
    }

    assert_response :created
    location = Location.find(response.parsed_body.dig("location", "id"))
    assert_equal "proposed", location.verification_status
    assert_includes club.organisation_locations.map(&:location_id), location.id

    # A fellow member sees and opens the venue while it awaits verification...
    sign_in_as(users(:five))
    get api_v1_locations_path
    ids = response.parsed_body.fetch("locations").map { |row| row.fetch("id") }
    assert_includes ids, location.id

    get api_v1_location_path(location)
    assert_response :success

    # ...an outsider does not.
    sign_in_as(users(:one))
    get api_v1_locations_path
    ids = response.parsed_body.fetch("locations").map { |row| row.fetch("id") }
    assert_not_includes ids, location.id
  end

  test "a member can show a proposal another officer made for their organisation" do
    club = organisations(:sydney_club)
    proposal = Location.create!(name: "Officer's Beach", verification_status: "proposed",
                                proposed_by_account: accounts(:two))
    club.organisation_locations.build(location: proposal).save(validate: false)

    sign_in_as(users(:five))

    get api_v1_location_path(proposal)

    assert_response :success
  end

  test "only an owner or administrator may propose a venue for an organisation" do
    club = organisations(:sydney_club)
    sign_in_as(users(:five)) # a plain member, not an officer

    post api_v1_locations_path, params: {
      location: { name: "Nope Beach", location_type: "beach", organisation_id: club.id }
    }

    assert_response :forbidden
    assert_not Location.exists?(name: "Nope Beach")
  end

  test "address proposals are marked pending and enqueue geocoding" do
    sign_in_as(@player)

    with_geocoding_config do
      assert_enqueued_with(job: LocationGeocodingJob) do
        post api_v1_locations_path, params: {
          location: { name: "New Beach", locality: "Sydney", country_code: "AU" }
        }
      end
    end

    location = Location.find(response.parsed_body.dig("location", "id"))
    assert_equal "pending", location.geocoding_status
  end

  test "admin can verify a proposal" do
    proposal = Location.create!(name: "Proposed Beach")
    sign_in_as(@admin)

    post verify_api_v1_location_path(proposal)

    assert_response :success
    assert_equal "verified", proposal.reload.verification_status
    assert_equal @admin.account.id, proposal.verified_by_account_id
  end

  test "curator can verify and reject a proposal" do
    curator = users(:four)
    account = Account.create!(user: curator)
    proposal = Location.create!(name: "Curated Beach")
    sign_in_as(curator)

    post verify_api_v1_location_path(proposal)
    assert_response :success
    assert_equal account.id, proposal.reload.verified_by_account_id

    post reject_api_v1_location_path(proposal)
    assert_response :success
    proposal.reload
    assert_equal "rejected", proposal.verification_status
    assert_nil proposal.verified_by_account_id
    assert_nil proposal.verified_at
  end

  test "admin approves with is_place_to_play true atomically" do
    proposal = Location.create!(name: "Playable Beach")
    sign_in_as(@admin)

    post verify_api_v1_location_path(proposal), params: { is_place_to_play: true }

    assert_response :success
    proposal.reload
    assert_equal "verified", proposal.verification_status
    assert_equal true, proposal.is_place_to_play
    assert_equal @admin.account.id, proposal.verified_by_account_id
    assert_not_nil proposal.verified_at
  end

  test "admin approves with is_place_to_play false" do
    proposal = Location.create!(name: "Plain Beach")
    sign_in_as(@admin)

    post verify_api_v1_location_path(proposal), params: { is_place_to_play: false }

    assert_response :success
    assert_equal false, proposal.reload.is_place_to_play
  end

  test "verify without the flag defaults to true" do
    proposal = Location.create!(name: "Default Beach")
    sign_in_as(@admin)

    post verify_api_v1_location_path(proposal)

    assert_response :success
    assert_equal true, proposal.reload.is_place_to_play
  end

  test "verify with nested location param also works" do
    proposal = Location.create!(name: "Nested Beach")
    sign_in_as(@admin)

    post verify_api_v1_location_path(proposal), params: { location: { is_place_to_play: "true" } }

    assert_response :success
    assert_equal true, proposal.reload.is_place_to_play
  end

  test "verify with invalid flag is rejected and record stays proposed" do
    proposal = Location.create!(name: "Bad Flag Beach")
    sign_in_as(@admin)

    post verify_api_v1_location_path(proposal), params: { is_place_to_play: "banana" }

    assert_response :unprocessable_entity
    proposal.reload
    assert_equal "proposed", proposal.verification_status
    # Default is now true, so the proposal retains its default value
    assert_equal true, proposal.is_place_to_play
  end

  test "ordinary users cannot set the flag through create" do
    sign_in_as(@player)

    post api_v1_locations_path, params: {
      location: { name: "Forged Beach", is_place_to_play: true }
    }

    assert_response :created
    location = Location.find(response.parsed_body.dig("location", "id"))
    # Default for proposed locations is now true, and ordinary users' flag is ignored
    assert_equal true, location.is_place_to_play
    assert_equal "proposed", location.verification_status
  end

  test "curator direct create captures is_place_to_play atomically" do
    curator = users(:four)
    Account.create!(user: curator) unless curator.account
    sign_in_as(curator)

    post api_v1_locations_path, params: {
      location: { name: "Curator Beach", is_place_to_play: true }
    }

    assert_response :created
    location = Location.find(response.parsed_body.dig("location", "id"))
    assert_equal "verified", location.verification_status
    assert_equal true, location.is_place_to_play
    assert_equal curator.account.id, location.verified_by_account_id
  end

  test "admin can reclassify a verified location without changing verification" do
    location = Location.create!(name: "Reclassify Beach", is_place_to_play: true)
    location.verify!(accounts(:two))
    sign_in_as(@admin)

    patch api_v1_location_path(location), params: { location: { is_place_to_play: false } }

    assert_response :success
    location.reload
    assert_equal false, location.is_place_to_play
    assert_equal "verified", location.verification_status
  end

  test "nearby returns only curated active verified locations with coordinates" do
    curated = Location.create!(
      name: "Curated Nearby Beach", verification_status: "verified", verified_at: Time.current,
      source: "test", latitude: -33.921, longitude: 151.26, is_place_to_play: true
    )
    Location.create!(
      name: "Uncurated Beach", verification_status: "verified", verified_at: Time.current,
      source: "test", latitude: -33.921, longitude: 151.26, is_place_to_play: false
    )
    Location.create!(
      name: "Proposed Curated Beach", verification_status: "proposed",
      latitude: -33.921, longitude: 151.26, is_place_to_play: true
    )
    Location.create!(
      name: "No Coords Beach", verification_status: "verified", verified_at: Time.current,
      source: "test", is_place_to_play: true
    )

    # Anonymous access — no sign_in_as.
    get nearby_api_v1_locations_path, params: { latitude: -33.92, longitude: 151.26, radius_km: 25 }

    assert_response :success
    ids = response.parsed_body.fetch("locations").map { |row| row.fetch("id") }
    assert_equal [ curated.id ], ids
  end

  test "nearby includes zero-count curated locations and counts active orgs and independent groups" do
    location = Location.create!(
      name: "Counted Beach", verification_status: "verified", verified_at: Time.current,
      source: "test", latitude: -33.921, longitude: 151.26, is_place_to_play: true
    )
    lonely = Location.create!(
      name: "Lonely Curated Beach", verification_status: "verified", verified_at: Time.current,
      source: "test", latitude: -33.922, longitude: 151.26, is_place_to_play: true
    )
    club = organisations(:sydney_club)
    club.organisation_locations.create!(location: location)
    club.update!(default_location: location)
    Group.create!(name: "Counted Independent Squad", visibility: "shared", status: "active", default_location: location)
    Group.create!(name: "Counted Private Squad", visibility: "private", status: "active", default_location: location)
    Group.create!(name: "Counted Org Squad", visibility: "shared", status: "active",
                  organisation: club, default_location: location)
    archived_club = Organisation.create!(name: "Archived Counted Club", status: "archived")
    archived_club.organisation_locations.create!(location: location)
    archived_club.update!(default_location: location)

    get nearby_api_v1_locations_path, params: { latitude: -33.92, longitude: 151.26, radius_km: 25 }

    assert_response :success
    rows = response.parsed_body.fetch("locations").index_by { |row| row.fetch("id") }
    counted = rows.fetch(location.id)
    assert_equal 1, counted.fetch("organisations_count")
    assert_equal 1, counted.fetch("independent_groups_count")
    assert_equal 0, rows.fetch(lonely.id).fetch("organisations_count")
    assert_equal 0, rows.fetch(lonely.id).fetch("independent_groups_count")
  end

  test "nearby excludes locations outside the radius and sorts by distance" do
    near = Location.create!(
      name: "Near Beach", verification_status: "verified", verified_at: Time.current,
      source: "test", latitude: -33.921, longitude: 151.26, is_place_to_play: true
    )
    far = Location.create!(
      name: "Far Beach", verification_status: "verified", verified_at: Time.current,
      source: "test", latitude: -33.95, longitude: 151.26, is_place_to_play: true
    )
    # ~200km south — outside the 25km radius.
    Location.create!(
      name: "Outside Beach", verification_status: "verified", verified_at: Time.current,
      source: "test", latitude: -35.6, longitude: 151.26, is_place_to_play: true
    )

    get nearby_api_v1_locations_path, params: { latitude: -33.92, longitude: 151.26, radius_km: 25 }

    assert_response :success
    names = response.parsed_body.fetch("locations").map { |row| row.fetch("name") }
    assert_equal [ "Near Beach", "Far Beach" ], names
    assert far
    assert near
  end

  test "nearby rejects invalid coordinates and caps limits" do
    get nearby_api_v1_locations_path, params: { latitude: -33.92 }

    assert_response :unprocessable_entity
    assert_includes response.parsed_body.fetch("errors"),
                    "latitude, longitude and radius_km must be provided together"

    get nearby_api_v1_locations_path,
        params: { latitude: -33.92, longitude: 151.26, radius_km: 25, limit: 999 }

    assert_response :success
    assert_operator response.parsed_body.fetch("locations").length, :<=, 50
  end

  test "nearby does not expose private or moderation fields" do
    Location.create!(
      name: "Safe Beach", verification_status: "verified", verified_at: Time.current,
      source: "test", latitude: -33.921, longitude: 151.26, is_place_to_play: true,
      proposed_by_account: accounts(:two)
    )

    get nearby_api_v1_locations_path, params: { latitude: -33.92, longitude: 151.26, radius_km: 25 }

    assert_response :success
    row = response.parsed_body.fetch("locations").first
    %w[id name slug locality distance_km organisations_count independent_groups_count].each do |key|
      assert row.key?(key), "expected #{key} in nearby payload"
    end
    %w[proposed_by_account_id verified_by_account_id verified_at internal_notes].each do |key|
      assert_not row.key?(key), "did not expect #{key} in nearby payload"
    end
  end

  test "ordinary users cannot moderate or change location lifecycle" do
    proposal = Location.create!(name: "Protected Beach")
    sign_in_as(@player)

    post verify_api_v1_location_path(proposal)
    assert_response :forbidden
    post reject_api_v1_location_path(proposal)
    assert_response :forbidden
    post archive_api_v1_location_path(proposal)
    assert_response :forbidden
    post activate_api_v1_location_path(proposal)
    assert_response :forbidden
  end

  test "admin can archive and reactivate a location" do
    sign_in_as(@admin)

    post archive_api_v1_location_path(@verified)
    assert_response :success
    assert_equal "archived", @verified.reload.status
    assert_not_nil @verified.archived_at

    post activate_api_v1_location_path(@verified)
    assert_response :success
    assert_equal "active", @verified.reload.status
    assert_nil @verified.archived_at
  end

  test "merged locations cannot be activated" do
    target = Location.create!(name: "Canonical Beach")
    merged = Location.create!(name: "Old Beach", status: "merged", merged_into: target)
    sign_in_as(@admin)

    post activate_api_v1_location_path(merged)

    assert_response :unprocessable_entity
    assert_equal "merged", merged.reload.status
    assert_includes response.parsed_body.fetch("errors"), "Merged locations cannot be activated"
  end

  test "created by me lists every lifecycle and verification state for only the current account" do
    account_player = users(:five)
    own_proposal = Location.create!(name: "My Pending Beach", proposed_by_account: account_player.account)
    own_rejected = Location.create!(
      name: "My Rejected Beach",
      proposed_by_account: account_player.account,
      verification_status: "rejected"
    )
    own_archived = Location.create!(
      name: "My Archived Beach",
      proposed_by_account: account_player.account,
      status: "archived"
    )
    Location.create!(name: "Another Account Beach", proposed_by_account: accounts(:two))
    sign_in_as(account_player)

    get api_v1_locations_path, params: { created_by_me: 1, per_page: 100 }

    assert_response :success
    ids = response.parsed_body.fetch("locations").map { |row| row.fetch("id") }
    assert_equal [ own_archived.id, own_proposal.id, own_rejected.id ].sort, ids.sort
  end

  test "created by me returns no unowned locations when the user has no account" do
    unowned = Location.create!(name: "Legacy Unowned Beach")
    sign_in_as(@player)

    get api_v1_locations_path, params: { created_by_me: 1 }

    assert_response :success
    assert_empty response.parsed_body.fetch("locations")
    assert_not_nil unowned
  end

  test "changing an automatically geocoded address clears stale coordinates when geocoding is disabled" do
    location = Location.create!(
      name: "Old Beach",
      locality: "Sydney",
      country_code: "AU",
      latitude: -33.9,
      longitude: 151.2,
      geocoding_status: "resolved",
      coordinate_source: "geoapify"
    )
    sign_in_as(@admin)

    patch api_v1_location_path(location), params: { location: { name: "New Beach" } }

    assert_response :success
    location.reload
    assert_nil location.latitude
    assert_nil location.longitude
    assert_nil location.coordinate_source
    assert_equal "not_requested", location.geocoding_status
  end

  test "changing an address does not clear manual coordinates" do
    location = Location.create!(
      name: "Old Beach",
      locality: "Sydney",
      country_code: "AU",
      latitude: -33.9,
      longitude: 151.2,
      geocoding_status: "manual",
      coordinate_source: "manual"
    )
    sign_in_as(@admin)

    patch api_v1_location_path(location), params: { location: { name: "New Beach" } }

    assert_response :success
    location.reload
    assert_equal BigDecimal("-33.9"), location.latitude
    assert_equal "manual", location.coordinate_source
    assert_equal "manual", location.geocoding_status
  end

  test "index filters by is_place_to_play true returns only curated places" do
    curated = Location.create!(
      name: "Curated Beach",
      verification_status: "verified",
      verified_at: Time.current,
      source: "test",
      is_place_to_play: true
    )
    Location.create!(
      name: "Uncurated Beach",
      verification_status: "verified",
      verified_at: Time.current,
      source: "test",
      is_place_to_play: false
    )
    sign_in_as(@admin)

    get api_v1_locations_path, params: { is_place_to_play: true, per_page: 100 }

    assert_response :success
    ids = response.parsed_body.fetch("locations").map { |row| row.fetch("id") }
    assert_equal [ curated.id ], ids
  end

  test "index filters by is_place_to_play false returns only non-curated places" do
    # Note: the setup method creates @verified with is_place_to_play: false (default)
    curated = Location.create!(
      name: "Curated Beach",
      verification_status: "verified",
      verified_at: Time.current,
      source: "test",
      is_place_to_play: true
    )
    uncurated = Location.create!(
      name: "Uncurated Beach",
      verification_status: "verified",
      verified_at: Time.current,
      source: "test",
      is_place_to_play: false
    )
    sign_in_as(@admin)

    get api_v1_locations_path, params: { is_place_to_play: false, per_page: 100 }

    assert_response :success
    ids = response.parsed_body.fetch("locations").map { |row| row.fetch("id") }
    # Includes both the setup location (@verified) and our test uncurated location
    assert_includes ids, uncurated.id
    assert_includes ids, @verified.id
    assert_not_includes ids, curated.id
    assert_equal 2, ids.length
  end

  test "index without is_place_to_play returns all locations regardless of flag" do
    curated = Location.create!(
      name: "Curated Beach",
      verification_status: "verified",
      verified_at: Time.current,
      source: "test",
      is_place_to_play: true
    )
    uncurated = Location.create!(
      name: "Uncurated Beach",
      verification_status: "verified",
      verified_at: Time.current,
      source: "test",
      is_place_to_play: false
    )
    sign_in_as(@admin)

    get api_v1_locations_path, params: { per_page: 100 }

    assert_response :success
    ids = response.parsed_body.fetch("locations").map { |row| row.fetch("id") }
    # Includes setup location + our two test locations
    assert_includes ids, curated.id
    assert_includes ids, uncurated.id
    assert_includes ids, @verified.id
    assert_equal 3, ids.length
  end

  test "verified locations can be listed by search with the attach filters applied" do
    Location.create!(name: "Pending Beach")
    sign_in_as(@player)

    # The organisation attach picker combines a search (which joins aliases)
    # with the verification and status filters and the ownership scope. The
    # combination must not raise, and must exclude anything unverified.
    get api_v1_locations_path, params: {
      q: "coogee",
      verification_status: "verified",
      status: "active"
    }

    assert_response :success
    ids = response.parsed_body.fetch("locations").map { |row| row.fetch("id") }
    assert_equal [ @verified.id ], ids
  end

  test "the attach filters exclude proposals and archived locations" do
    archived = Location.create!(
      name: "Old Beach",
      verification_status: "verified",
      verified_at: Time.current,
      verified_by_account: @admin.account,
      status: "archived"
    )
    sign_in_as(@player)

    get api_v1_locations_path, params: {
      verification_status: "verified",
      status: "active"
    }

    assert_response :success
    ids = response.parsed_body.fetch("locations").map { |row| row.fetch("id") }
    assert_includes ids, @verified.id
    assert_not_includes ids, archived.id
  end

  private

  def with_geocoding_config
    previous_enabled = ENV["GEOCODING_ENABLED"]
    previous_key = ENV["GEOAPIFY_API_KEY"]
    ENV["GEOCODING_ENABLED"] = "true"
    ENV["GEOAPIFY_API_KEY"] = "test-key"
    yield
  ensure
    ENV["GEOCODING_ENABLED"] = previous_enabled
    ENV["GEOAPIFY_API_KEY"] = previous_key
  end
end
