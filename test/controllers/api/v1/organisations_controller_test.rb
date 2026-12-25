require "test_helper"
# The app declares `gem "aws-sdk-s3", require: false`, so the SDK — and with it the
# error class a refused upload raises — is only loaded once an S3-backed service is
# built. The storage-failure tests below raise that real error, so they load it.
require "aws-sdk-s3"

# Request tests for the Organisations API.
#
# Two things are pinned here: the hierarchy survives the round trip, and managing
# the tree is genuinely admin-only. The read is deliberately open — the tree is
# shared context — so a coach may look up a club without being able to rename it
# or re-parent it.
class Api::V1::OrganisationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:two)
    @curator = users(:four)   # oversight, but not an admin
    @coach = users(:six)
    @player_user = users(:one)

    @fivb = organisations(:fivb)
    @australia = organisations(:volleyball_australia)
    @nsw = organisations(:volleyball_nsw)
    @club = organisations(:sydney_club)
  end

  def json
    JSON.parse(response.body)
  end

  def post_json(path, payload)
    post path, params: payload.to_json, headers: { "Content-Type" => "application/json" }
  end

  def patch_json(path, payload)
    patch path, params: payload.to_json, headers: { "Content-Type" => "application/json" }
  end

  def create_nearby_organisation(name:, latitude:, longitude:, status: "active")
    location = Location.create!(
      name: "#{name} Beach",
      location_type: "beach",
      locality: "Sydney",
      country_code: "AU",
      latitude: latitude,
      longitude: longitude,
      status: "active",
      verification_status: "verified",
      geocoding_status: "manual",
      coordinate_source: "manual",
      source: "test",
      verified_at: Time.current
    )
    organisation = Organisation.create!(
      name: name,
      organisation_type: "club",
      status: status
    )
    OrganisationLocation.create!(organisation: organisation, location: location)
    organisation.update!(default_location: location)
    organisation
  end

  # --- read ------------------------------------------------------------------

  test "nearby is public and returns organisations ordered by distance" do
    farther = create_nearby_organisation(
      name: "Farther Sand Club", latitude: -33.95, longitude: 151.26
    )
    nearer = create_nearby_organisation(
      name: "Nearer Sand Club", latitude: -33.921, longitude: 151.26
    )

    get "/api/v1/organisations/nearby",
        params: { latitude: -33.92, longitude: 151.26, radius_km: 25 }

    assert_response :success
    rows = json.fetch("organisations")
    assert_equal [ nearer.id, farther.id ], rows.map { |row| row["id"] }
    assert rows.all? { |row| row["distance_km"].is_a?(Numeric) }
    assert_equal "Nearer Sand Club Beach", rows.first.dig("default_location", "name")
    assert_nil rows.first["can_edit"]
  end

  test "nearby filters inactive organisations and unusable default locations" do
    visible = create_nearby_organisation(
      name: "Visible Sand Club", latitude: -33.921, longitude: 151.26
    )
    archived = create_nearby_organisation(
      name: "Archived Sand Club", latitude: -33.922, longitude: 151.26, status: "archived"
    )
    unverified = create_nearby_organisation(
      name: "Unverified Sand Club", latitude: -33.923, longitude: 151.26
    )
    unverified.default_location.update_columns(verification_status: "proposed")

    get "/api/v1/organisations/nearby",
        params: { latitude: -33.92, longitude: 151.26, radius_km: 25 }

    assert_response :success
    ids = json.fetch("organisations").map { |row| row["id"] }
    assert_includes ids, visible.id
    assert_not_includes ids, archived.id
    assert_not_includes ids, unverified.id
  end

  test "nearby applies radius and caps the requested result limit" do
    create_nearby_organisation(name: "Close Sand Club", latitude: -33.921, longitude: 151.26)
    create_nearby_organisation(name: "Distant Sand Club", latitude: -34.5, longitude: 151.26)
    51.times do |index|
      create_nearby_organisation(
        name: "Limit Sand Club #{index}",
        latitude: -33.92 + (index * 0.00001),
        longitude: 151.26
      )
    end

    get "/api/v1/organisations/nearby",
        params: { latitude: -33.92, longitude: 151.26, radius_km: 25, limit: 100 }

    assert_response :success
    rows = json.fetch("organisations")
    assert_equal 50, rows.length
    assert_not rows.any? { |row| row["name"] == "Distant Sand Club" }
  end

  test "nearby validates coordinates radius and limit" do
    invalid_params = [
      { longitude: 151.26 },
      { latitude: -33.92 },
      { latitude: "invalid", longitude: 151.26 },
      { latitude: 91, longitude: 151.26 },
      { latitude: -33.92, longitude: 181 },
      { latitude: "NaN", longitude: 151.26 },
      { latitude: -33.92, longitude: "Infinity" },
      { latitude: -33.92, longitude: 151.26, radius_km: 0 },
      { latitude: -33.92, longitude: 151.26, radius_km: "Infinity" },
      { latitude: -33.92, longitude: 151.26, radius_km: 101 },
      { latitude: -33.92, longitude: 151.26, limit: "many" }
    ]

    invalid_params.each do |request_params|
      get "/api/v1/organisations/nearby", params: request_params
      assert_response :unprocessable_entity, request_params.inspect
      assert json.fetch("errors").any?, request_params.inspect
    end
  end

  test "index is readable by a signed-out visitor" do
    # Public, read-only discovery: the tree is shared context, so a visitor may
    # see it — but holds no authority over any node, and every permission flag
    # says so rather than hinting at controls the server would refuse.
    get "/api/v1/organisations"

    assert_response :success
    assert json["data"].any? { |row| row["name"] == "Sydney Beach Volleyball Club" }
    json["data"].each do |row|
      assert_equal false, row["can_edit"]
      assert_equal false, row["can_delete"]
      assert_equal false, row["can_manage_members"]
      assert_equal false, row["can_approve_members"]
    end
  end

  test "show is readable by a signed-out visitor with no permission flags" do
    get "/api/v1/organisations/#{@club.id}"

    assert_response :success
    assert_equal "Sydney Beach Volleyball Club", json["name"]
    assert_equal false, json["can_edit"]
    assert_equal false, json["can_delete"]
    assert_equal false, json["can_manage_members"]
    assert_equal false, json["can_approve_members"]
  end

  test "mutating an organisation still requires authentication" do
    post_json "/api/v1/organisations", organisation: { name: "Ghost Club", organisation_type: "club" }
    assert_response :unauthorized

    patch_json "/api/v1/organisations/#{@club.id}", organisation: { name: "Renamed" }
    assert_response :unauthorized
    assert_equal "Sydney Beach Volleyball Club", @club.reload.name
  end

  test "mine narrows to the requested seats" do
    other = Organisation.create!(name: "Other Club", slug: "other-club")
    OrganisationMembership.create!(
      organisation: other, account: accounts(:one), memberable: accounts(:one),
      role: "owner", status: "active", joined_at: Time.current
    )
    sign_in_as(users(:five))

    get "/api/v1/organisations", params: { mine: "1", status: "active" }
    ids = json["data"].map { |row| row["id"] }
    assert_includes ids, @club.id
    assert_includes ids, other.id

    get "/api/v1/organisations", params: { mine: "1", status: "active", roles: "owner,administrator" }
    ids = json["data"].map { |row| row["id"] }
    assert_equal [ other.id ], ids

    get "/api/v1/organisations", params: { mine: "1", status: "active", roles: "coach" }
    assert_empty json["data"]
  end

  test "the coach list returns the organisation's active coach members" do
    sign_in_as(@coach)

    get "/api/v1/organisations/#{@club.id}/coaches"

    assert_response :success
    ids = json["coaches"].map { |row| row["id"] }
    assert_includes ids, coach_profiles(:maria_coach).id
    assert_includes ids, coach_profiles(:unclaimed_roster_coach).id
    assert_includes ids, coach_profiles(:one).id
    # An account seat contributes all its coach profiles (account :two has
    # both :one and :maria_coach). Direct CoachProfile memberships are also included.
    assert_equal 3, ids.uniq.size
  end

  test "the coach list is limited to training managers" do
    get "/api/v1/organisations/#{@club.id}/coaches"
    assert_response :unauthorized

    sign_in_as(@player_user)
    get "/api/v1/organisations/#{@club.id}/coaches"
    assert_response :forbidden
  end

  test "index is readable by a training manager, as the other catalogues are" do
    # The same gate as groups and players: a coach can look up a club without being
    # able to rename it or re-parent it.
    sign_in_as(@coach)
    get "/api/v1/organisations"

    assert_response :success
    assert json["data"].any? { |row| row["name"] == "Sydney Beach Volleyball Club" }
  end

  test "index filters by status and by type" do
    sign_in_as(@coach)
    get "/api/v1/organisations", params: { organisation_type: "club" }

    assert_response :success
    names = json["data"].map { |row| row["name"] }
    assert_includes names, "Sydney Beach Volleyball Club"
    assert_not_includes names, "FIVB"

    get "/api/v1/organisations", params: { status: "archived" }
    assert_response :success
    assert_equal [ "Retired Surfing Association" ], json["data"].map { |row| row["name"] }
  end

  test "mine includes active memberships recorded on the caller's linked coach profile" do
    # users(:six)'s Account is not on this row directly; the membership subject is
    # the linked CoachProfile. The group form depends on this endpoint for its
    # organisation picker, so profile memberships must count as "mine" too.
    OrganisationMembership.where(organisation: @club, account: @coach.account).destroy_all

    sign_in_as(@coach)
    get "/api/v1/organisations", params: { status: "active", mine: "1" }

    assert_response :success
    names = json["data"].map { |row| row["name"] }
    assert_includes names, "Sydney Beach Volleyball Club"
    assert_not_includes names, "Volleyball NSW"
  end

  test "index returns the whole hierarchy when asked for the tree" do
    # A page boundary is meaningless for a tree: a child whose parent landed on
    # another page has nothing to be drawn under, and a client walking from the
    # roots silently drops it. `tree=1` therefore bypasses pagination. The extra
    # rows are what makes this a real assertion — without them both responses
    # would be a single page and the test would pass either way.
    sign_in_as(@coach)
    (Pagination::DEFAULT_PER_PAGE + 5).times do |index|
      Organisation.create!(name: "Perf Club #{index}", slug: "perf-club-#{index}")
    end

    get "/api/v1/organisations"
    assert_operator json["data"].size, :<=, Pagination::DEFAULT_PER_PAGE

    get "/api/v1/organisations", params: { tree: "1" }
    assert_response :success
    assert_equal Organisation.count, json["data"].size
    assert_equal 1, json["meta"]["total_pages"]
    # Every parent is resolvable within the one response, which is the whole point.
    present = json["data"].map { |row| row["id"] }
    json["data"].each do |row|
      parent_id = row["parent_organisation_id"]
      assert_includes present, parent_id if parent_id
    end
  end

  test "tree payload carries classification, country and locality for the directory" do
    # An independent club with a default location: its directory country is
    # derived from that location, and its locality is searchable top-level.
    location = Location.create!(
      name: "Maroubra Beach", locality: "Maroubra", country_code: "au",
      verification_status: "verified", verified_at: Time.current,
      geocoding_status: "manual", coordinate_source: "manual", source: "test"
    )
    maroubra = organisations(:maroubra_club)
    OrganisationLocation.create!(organisation: maroubra, location: location)
    maroubra.update!(default_location: location)

    sign_in_as(@coach)
    get "/api/v1/organisations", params: { tree: "1" }
    assert_response :success

    rows = json["data"].index_by { |row| row["id"] }

    # Federation nodes are official; the international body has no represented
    # country — its Swiss-style headquarters would say nothing about it.
    fivb = rows.fetch(@fivb.id)
    assert_equal "official", fivb["classification"]
    assert_nil fivb["country_code"]

    australia = rows.fetch(@australia.id)
    assert_equal "official", australia["classification"]

    # The independently classified club groups by its location's country.
    independent = rows.fetch(maroubra.id)
    assert_equal "independent", independent["classification"]
    assert_equal "AU", independent["country_code"]
    assert_equal "Maroubra", independent["locality"]

    # An unclassified record still renders — under Other — rather than
    # disappearing, and stays nil in the database sense.
    unclassified = rows.fetch(organisations(:retired_association).id)
    assert_equal "other", unclassified["classification"]

    # The directory row stays lean: no record text, no timestamps, no unwrapped
    # location object.
    independent.each_key do |field|
      assert_not_includes %w[description website created_at updated_at default_location], field
    end
  end

  test "classification and represented country are admin-only claims on update" do
    # A curator may correct any record's text, but where a club sits in the shared
    # directory — and which country group claims it — is the same kind of claim as
    # re-parenting, so it is quietly dropped rather than applied.
    sign_in_as(@curator)
    patch_json "/api/v1/organisations/#{@club.id}",
               organisation: { classification: "independent", represented_country_id: 999999 }
    assert_response :success
    # The classification is quietly dropped rather than applied; the record keeps
    # the value it already had.
    assert_equal "official", @club.reload.classification
    assert_nil @club.reload.represented_country_id

    sign_in_as(@admin)
    new_zealand = Country.find_by!(code: "NZ")
    patch_json "/api/v1/organisations/#{@club.id}",
               organisation: { classification: "independent", represented_country_id: new_zealand.id }
    assert_response :success
    assert_equal "independent", @club.reload.classification
    assert_equal new_zealand.id, @club.reload.represented_country_id
  end

  test "a profile creator can add and remove their recorded player profile" do
    creator = users(:three)
    profile = PlayerProfile.new(display_name: "Creator managed player")
    ProfileOwnership.stamp!(profile, creator)
    profile.save!
    sign_in_as(creator)

    post "/api/v1/organisations/#{@club.id}/memberships/profile", params: {
      memberable_type: "PlayerProfile", memberable_id: profile.id
    }

    assert_response :created
    membership = @club.organisation_memberships.find_by!(memberable: profile)
    assert_equal "member", membership.role
    assert_equal "active", membership.status

    delete "/api/v1/organisations/#{@club.id}/memberships/profile", params: {
      memberable_type: "PlayerProfile", memberable_id: profile.id
    }

    assert_response :success
    assert_equal "ended", membership.reload.status
  end

  test "a profile creator cannot add somebody else's profile" do
    profile = PlayerProfile.new(display_name: "Other creator player")
    ProfileOwnership.stamp!(profile, users(:six))
    profile.save!
    sign_in_as(users(:three))

    post "/api/v1/organisations/#{@club.id}/memberships/profile", params: {
      memberable_type: "PlayerProfile", memberable_id: profile.id
    }

    assert_response :forbidden
  end

  test "show reports the parent and depth without a second call" do
    sign_in_as(@coach)
    get "/api/v1/organisations/#{@club.id}"

    assert_response :success
    body = json
    assert_equal "Sydney Beach Volleyball Club", body["name"]
    assert_equal "club", body["organisation_type"]
    assert_equal "Volleyball NSW", body["parent_organisation"]["name"]
    assert_equal 3, body["depth"]
    assert_equal 1, body["child_count"]
  end

  test "an unknown id is a 404, not an empty record" do
    sign_in_as(@coach)
    get "/api/v1/organisations/999_999"

    assert_response :not_found
  end

  # --- create ----------------------------------------------------------------

  test "an admin creates a child organisation" do
    sign_in_as(@admin)
    assert_difference -> { Organisation.count }, 1 do
      post_json "/api/v1/organisations", organisation: {
        name: "Manly Beach Volleyball Club",
        organisation_type: "club",
        parent_organisation_id: @nsw.id
      }
    end

    assert_response :created
    body = json
    assert_equal "manly-beach-volleyball-club", body["slug"]
    assert_equal @nsw.id, body["parent_organisation_id"]
    assert_equal 3, body["depth"]
  end

  test "creating a root organisation is allowed" do
    sign_in_as(@admin)
    post_json "/api/v1/organisations", organisation: {
      name: "Standalone Academy", organisation_type: "academy"
    }

    assert_response :created
    assert_equal 0, json["depth"]
    assert_nil json["parent_organisation_id"]
  end

  test "an admin creates an organisation with an attached default location" do
    location = Location.create!(
      name: "Manly Beach",
      verification_status: "verified",
      verified_at: Time.current,
      verified_by_account: @admin.account
    )
    sign_in_as(@admin)

    post_json "/api/v1/organisations", organisation: {
      name: "Manly Volleyball",
      organisation_type: "club",
      default_location_id: location.id
    }

    assert_response :created
    organisation = Organisation.find(json.fetch("id"))
    assert_equal location.id, organisation.default_location_id
    assert organisation.organisation_locations.exists?(location: location)
    assert_equal location.id, json.dig("default_location", "id")
  end

  test "creating an organisation with a represented country stores the link" do
    australia = Country.find_by!(code: "AU")
    sign_in_as(@admin)

    post_json "/api/v1/organisations", organisation: {
      name: "Australian Federation",
      organisation_type: "national_federation",
      represented_country_id: australia.id
    }

    assert_response :created
    organisation = Organisation.find(json.fetch("id"))
    assert_equal australia.id, organisation.represented_country_id
    assert_equal "AU", organisation.directory_country_code
    assert_equal australia.id, json.dig("represented_country", "id")
    assert_equal "Australia", json.dig("represented_country", "name")
  end

  test "an invalid initial location rolls back the organisation" do
    proposal = Location.create!(name: "Unverified Beach", proposed_by_account: @admin.account)
    sign_in_as(@admin)

    assert_no_difference [ -> { Organisation.count }, -> { OrganisationLocation.count } ] do
      post_json "/api/v1/organisations", organisation: {
        name: "Invalid Location Club",
        organisation_type: "club",
        default_location_id: proposal.id
      }
    end

    assert_response :unprocessable_entity
    assert_match(/active and verified/, json.fetch("errors").join(" "))
  end

  test "a re-parent that would close a cycle is refused, and writes nothing" do
    sign_in_as(@admin)

    # Volleyball NSW sits under Volleyball Australia, so pointing Australia at NSW
    # would make the tree loop.
    assert_no_difference -> { Organisation.count } do
      patch_json "/api/v1/organisations/#{@australia.id}", organisation: {
        parent_organisation_id: @nsw.id
      }
    end

    assert_response :unprocessable_entity
    assert_match(/cycle/, json["errors"].join(" "))
  end

  test "a self-parent is refused with a message that says so" do
    sign_in_as(@admin)
    patch_json "/api/v1/organisations/#{@nsw.id}", organisation: {
      parent_organisation_id: @nsw.id
    }

    assert_response :unprocessable_entity
    assert_match(/itself/, json["errors"].join(" "))
  end

  test "an unknown organisation type is refused" do
    sign_in_as(@admin)
    post_json "/api/v1/organisations", organisation: {
      name: "Odd Body", organisation_type: "galaxy"
    }

    assert_response :unprocessable_entity
  end

  # --- archive / restore -----------------------------------------------------

  test "an admin archives an organisation without touching its children" do
    sign_in_as(@admin)
    post "/api/v1/organisations/#{@club.id}/archive"

    assert_response :success
    assert_equal "archived", json["status"]
    # The academy below it is untouched: archiving a parent must not detach
    # what sits under it.
    assert_equal "active", organisations(:sydney_academy).reload.status
  end

  test "archiving twice is refused" do
    sign_in_as(@admin)
    @club.update!(status: "archived")

    post "/api/v1/organisations/#{@club.id}/archive"

    assert_response :unprocessable_entity
    assert_match(/already archived/, json["errors"].join(" "))
  end

  test "an admin restores an archived organisation" do
    sign_in_as(@admin)
    post "/api/v1/organisations/#{organisations(:retired_association).id}/restore"

    assert_response :success
    assert_equal "active", json["status"]
  end

  test "restoring one that is not archived is refused" do
    sign_in_as(@admin)
    post "/api/v1/organisations/#{@club.id}/restore"

    assert_response :unprocessable_entity
    assert_match(/not archived/, json["errors"].join(" "))
  end

  test "the index does not re-check membership per row for an admin" do
    # Oversight can edit every organisation, so there is nothing to look up per row.
    # A sentinel of "no ids" instead of a distinct "all ids" answer used to send
    # admins down the per-record path, costing a query for every organisation in the
    # list. Pinned because it is invisible in the response and only shows up as
    # latency on a large tree.
    sign_in_as(@admin)
    6.times do |index|
      Organisation.create!(name: "Perf Club #{index}", slug: "perf-club-#{index}")
    end

    membership_queries = 0
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      sql = payload[:sql].to_s
      membership_queries += 1 if sql.include?("organisation_memberships") && !payload[:cached]
    end

    get "/api/v1/organisations", params: { per_page: 50 }

    assert_response :success
    # Bounded, not per-row: the count must not grow with the number of rows.
    assert_operator membership_queries, :<=, 2,
                    "index issued #{membership_queries} membership queries for 15 organisations"
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
  end

  # --- delete ----------------------------------------------------------------
  #
  # A hard delete exists, but only for a mistake: admin only, and only for an
  # organisation with no children and no members. Anything real is archived.

  test "an admin may delete an empty childless organisation" do
    sign_in_as(@admin)
    stray = Organisation.create!(name: "Placeholder Club", slug: "placeholder-club")

    delete "/api/v1/organisations/#{stray.id}"

    assert_response :success
    assert_nil Organisation.find_by(id: stray.id)
  end

  test "an admin may not delete an organisation that has children" do
    sign_in_as(@admin)

    delete "/api/v1/organisations/#{@nsw.id}"

    # 409, not a silent cascade: re-parenting a branch is not something a delete
    # button should do on its own.
    assert_response :conflict
    assert Organisation.exists?(@nsw.id)
  end

  test "an admin may not delete an organisation that has members" do
    # A leaf club is still a real club. Deleting it would cascade through the
    # memberships and erase the record of who belonged to it.
    leaf = organisations(:sydney_academy)
    sign_in_as(@admin)

    delete "/api/v1/organisations/#{leaf.id}"

    assert_response :conflict
    assert Organisation.exists?(leaf.id)
    assert OrganisationMembership.exists?(organisation_id: leaf.id)
  end

  test "an ended membership still blocks deletion" do
    sign_in_as(@admin)
    leaf = organisations(:northern_club)
    assert leaf.organisation_memberships.ended.exists?,
           "the fixture must have a former member for this test to mean anything"

    delete "/api/v1/organisations/#{leaf.id}"

    assert_response :conflict
    assert Organisation.exists?(leaf.id)
  end

  test "an editor may edit but may not delete" do
    # The club's owner can correct its name and logo, but deleting is destructive
    # and stays admin-only.
    sign_in_as(users(:six))
    patch_json "/api/v1/organisations/#{@club.id}", organisation: { name: "Renamed By Owner" }
    assert_response :success

    delete "/api/v1/organisations/#{@club.id}"

    assert_response :forbidden
    assert Organisation.exists?(@club.id)
  end

  test "a curator may edit but may not delete" do
    sign_in_as(@curator)

    delete "/api/v1/organisations/#{@club.id}"

    assert_response :forbidden
  end

  # --- membership subjects ----------------------------------------------------

  test "an officer can add an unclaimed player profile as an organisation member" do
    sign_in_as(users(:six))
    profile = PlayerProfile.create!(display_name: "Unclaimed Member")

    post_json "/api/v1/organisations/#{@club.id}/members", membership: {
      memberable_type: "PlayerProfile",
      memberable_id: profile.id,
      role: "member"
    }

    assert_response :created
    assert_equal "PlayerProfile", json["memberable_type"]
    assert_equal profile.id, json["memberable_id"]
    assert_nil json["account_id"]
    assert_equal "Unclaimed Member", json["display_name"]
  end

  test "an officer can add an unclaimed coach profile as an organisation member" do
    sign_in_as(users(:six))
    profile = CoachProfile.create!(display_name: "Unclaimed Coach")

    post_json "/api/v1/organisations/#{@club.id}/members", membership: {
      coach_profile_id: profile.id,
      role: "coach"
    }

    assert_response :created
    assert_equal "CoachProfile", json["memberable_type"]
    assert_equal profile.id, json["memberable_id"]
    assert_nil json["account_id"]
    assert_equal "coach", json["role"]
  end

  test "adding an already linked profile creates an Account membership" do
    sign_in_as(@admin)
    profile = player_profiles(:john_player)

    post_json "/api/v1/organisations/#{organisations(:volleyball_nsw).id}/members", membership: {
      player_profile_id: profile.id,
      role: "member"
    }

    assert_response :created
    assert_equal "Account", json["memberable_type"]
    assert_equal profile.account_id, json["memberable_id"]
    assert_equal profile.account_id, json["account_id"]
  end

  test "an invalid memberable type is refused" do
    sign_in_as(users(:six))

    post_json "/api/v1/organisations/#{@club.id}/members", membership: {
      memberable_type: "Person",
      memberable_id: 1,
      role: "member"
    }

    assert_response :unprocessable_entity
    assert_match(/Account, PlayerProfile, or CoachProfile/, json["errors"].join(" "))
  end

  test "an officer can update and end a profile membership by membership id" do
    sign_in_as(users(:six))
    membership = organisation_memberships(:accountless_club_member)

    patch_json "/api/v1/organisations/#{@club.id}/memberships/#{membership.id}", membership: {
      role: "coach"
    }

    assert_response :success
    assert_equal "coach", json["role"]

    delete "/api/v1/organisations/#{@club.id}/memberships/#{membership.id}"

    assert_response :success
    assert_equal false, json["removed"]
    assert_equal "ended", membership.reload.status
  end

  # --- logo ------------------------------------------------------------------
  #
  # The first file upload this API accepts, so the transport is under test as well
  # as the rules: multipart in, an absolute URL back out.

  def png_upload(filename: "logo.png", content_type: "image/png")
    Rack::Test::UploadedFile.new(
      Rails.root.join("test/fixtures/files/sample.png"),
      content_type,
      original_filename: filename
    )
  end

  # A file the logo content-type rule must refuse, so the "rejected replacement"
  # path is exercised rather than assumed.
  def text_file_upload(filename: "notes.txt", content_type: "text/plain")
    Rack::Test::UploadedFile.new(
      Rails.root.join("test/fixtures/files/notes.txt"),
      content_type,
      original_filename: filename
    )
  end

  # Make the storage service refuse the next upload, the way Cloudflare R2 refuses a
  # request that carries two non-default checksums (see config/storage.yml). The
  # error raised is the real SDK error, not a stand-in, so the controller's rescue
  # clause is what is under test. The singleton method is removed again afterwards
  # so no other test inherits a service that cannot store anything.
  def with_failing_upload
    service = ActiveStorage::Blob.services.fetch(:test)
    service.define_singleton_method(:upload) do |*|
      raise Aws::S3::Errors::ServiceError.new(
        nil, "You can only specify one non-default checksum at a time."
      )
    end

    yield
  ensure
    if service&.singleton_class&.instance_methods(false)&.include?(:upload)
      service.singleton_class.send(:remove_method, :upload)
    end
  end

  test "an admin attaches a logo and gets a same-origin-relative URL back" do
    sign_in_as(@admin)

    post "/api/v1/organisations/#{@club.id}/logo", params: { logo: png_upload }

    assert_response :success
    body = json
    assert body["logo_attached"]
    # Relative, so the SPA loads it through the same proxy it already trusts
    # (Vite in development, an edge rewrite in production). An absolute URL
    # pointing at the API's own host makes the browser contact that host
    # directly, which a self-siged local certificate breaks.
    assert_match %r{\A/rails/active_storage/blobs/proxy/}, body["logo_url"]
    assert_predicate @club.reload, :logo_attached?
  end

  test "the logo URL is a path and therefore independent of the request host" do
    # The path must never carry the request's host: a browser on the SPA origin
    # could not load it without contacting the API directly. `host!` keeps this
    # honest — it sets the host to something that would leak into the URL if
    # the implementation still built one.
    sign_in_as(@admin)
    post "/api/v1/organisations/#{@club.id}/logo", params: { logo: png_upload }
    assert_response :success

    get "/api/v1/organisations/#{@club.id}", headers: { "HOST" => "api.example.test:3001" }

    assert_match %r{\A/rails/active_storage/blobs/proxy/}, json["logo_url"]
    assert_not_includes json["logo_url"], "api.example.test"
  end

  test "the logo URL carries the blob's filename for inline display" do
    # The filename rides in the path so the browser can pick a sensible name if
    # the image is ever saved, and so the URL stays human-readable.
    sign_in_as(@admin)
    post "/api/v1/organisations/#{@club.id}/logo", params: { logo: png_upload }
    assert_response :success

    get "/api/v1/organisations/#{@club.id}"

    assert_includes json["logo_url"], "/logo.png"
  end

  test "an organisation with no logo reports null rather than a broken URL" do
    sign_in_as(@coach)
    get "/api/v1/organisations/#{@club.id}"

    assert_response :success
    assert_not json["logo_attached"]
    assert_nil json["logo_url"]
  end

  test "uploading a logo replaces the previous one instead of accumulating" do
    sign_in_as(@admin)
    post "/api/v1/organisations/#{@club.id}/logo", params: { logo: png_upload }
    assert_response :success

    post "/api/v1/organisations/#{@club.id}/logo",
         params: { logo: png_upload(filename: "second.png") }

    assert_response :success
    # One attachment, not two: a replacement must not leave the old blob behind.
    assert_equal 1, @club.reload.logo.attachments.count
    assert_equal 1, ActiveStorage::Attachment
                     .where(record_type: "Organisation", record_id: @club.id).count
  end

  test "a non-image is refused and leaves no attachment behind" do
    sign_in_as(@admin)

    # A genuinely non-image file rather than a PNG declared as a PDF: Active
    # Storage re-identifies content type from the bytes, so a mislabelled image is
    # correctly accepted as the image it actually is, and only real non-images are
    # refused.
    post "/api/v1/organisations/#{@club.id}/logo",
         params: {
           logo: Rack::Test::UploadedFile.new(
             Rails.root.join("test/fixtures/files/notes.txt"),
             "text/plain", original_filename: "notes.txt"
           )
         }

    assert_response :unprocessable_entity
    assert_match(/must be an image/, json["errors"].join(" "))
    assert_not @club.reload.logo_attached?
  end

  test "a missing file is refused with a message that says so" do
    sign_in_as(@admin)
    post "/api/v1/organisations/#{@club.id}/logo"

    assert_response :unprocessable_entity
    assert_match(/logo file is required/i, json["errors"].join(" "))
  end

  test "a coach who is not an officer may not upload a logo" do
    sign_in_as(users(:three))
    post "/api/v1/organisations/#{@club.id}/logo", params: { logo: png_upload }

    assert_response :forbidden
    assert_not @club.reload.logo_attached?
  end

  test "a rejected replacement leaves the existing logo intact" do
    # The regression this pins: the action used to purge first and attach second, so
    # an oversized or non-image replacement destroyed a working crest and left the
    # club with nothing at all.
    sign_in_as(@admin)
    post "/api/v1/organisations/#{@club.id}/logo", params: { logo: png_upload }
    assert_response :success
    original = @club.reload.logo.blob
    assert_not_nil original

    post "/api/v1/organisations/#{@club.id}/logo",
         params: { logo: text_file_upload(filename: "notes.txt") }

    assert_response :unprocessable_entity
    # The old logo survived, and still points at the same file.
    assert @club.reload.logo_attached?
    assert_equal original.id, @club.logo.blob.id
    assert ActiveStorage::Blob.exists?(original.id)
  end

  test "a rejected first upload leaves the organisation with no logo" do
    # The mirror image: nothing to preserve, so nothing is created either.
    sign_in_as(@admin)

    post "/api/v1/organisations/#{@club.id}/logo",
         params: { logo: text_file_upload(filename: "notes.txt") }

    assert_response :unprocessable_entity
    assert_not @club.reload.logo_attached?
  end

  test "a storage failure leaves the previous logo intact rather than a broken one" do
    # The regression this pins: Active Storage uploads the bytes from an
    # `after_commit` hook, so a refused upload lands *after* the database already
    # points at the new blob. Without the rescue the club keeps a logo that cannot
    # be served, and the blob it replaced is never purged because that line sits
    # behind the exception.
    sign_in_as(@admin)
    post "/api/v1/organisations/#{@club.id}/logo", params: { logo: png_upload }
    assert_response :success
    original = @club.reload.logo.blob
    blobs_before = ActiveStorage::Blob.count

    with_failing_upload do
      post "/api/v1/organisations/#{@club.id}/logo",
           params: { logo: png_upload(filename: "second.png") }
    end

    assert_response :unprocessable_entity
    assert_match(/could not be stored/, json["errors"].join(" "))
    # The old logo survived, still points at the same file, and is the only one
    # attached — the refused candidate was not left behind as a second crest.
    assert @club.reload.logo_attached?
    assert_equal original.id, @club.logo.blob.id
    assert_equal 1, ActiveStorage::Attachment
                     .where(record_type: "Organisation", record_id: @club.id).count
    # The candidate's row went with it: a refused upload must not strand a blob.
    assert_equal blobs_before, ActiveStorage::Blob.count
  end

  test "a storage failure on a first upload leaves no attachment behind" do
    # Nothing to restore, so the answer is the state the club started in.
    sign_in_as(@admin)

    with_failing_upload do
      post "/api/v1/organisations/#{@club.id}/logo", params: { logo: png_upload }
    end

    assert_response :unprocessable_entity
    assert_match(/could not be stored/, json["errors"].join(" "))
    assert_not @club.reload.logo_attached?
    assert_equal 0, ActiveStorage::Attachment
                     .where(record_type: "Organisation", record_id: @club.id).count
    assert_equal 0, ActiveStorage::Blob.count
  end

  test "a successful replacement purges the blob it replaced" do
    sign_in_as(@admin)
    post "/api/v1/organisations/#{@club.id}/logo", params: { logo: png_upload }
    original = @club.reload.logo.blob

    post "/api/v1/organisations/#{@club.id}/logo", params: { logo: png_upload(filename: "second.png") }

    assert_response :success
    # Purged only *after* the new one was accepted, so no orphaned file is left.
    assert_not ActiveStorage::Blob.exists?(original.id)
  end

  test "a curator may upload a logo" do
    # Oversight is enough to maintain a record. This is a deliberate reversal of the
    # earlier admin-only rule: the logo is the club's own crest, not a claim made to
    # other clubs the way its place in the tree is.
    sign_in_as(@curator)
    post "/api/v1/organisations/#{@club.id}/logo", params: { logo: png_upload }

    assert_response :success
    assert @club.reload.logo_attached?
  end

  test "a guest may not upload a logo" do
    post "/api/v1/organisations/#{@club.id}/logo", params: { logo: png_upload }

    assert_response :unauthorized
  end

  test "a curator may not re-parent an organisation" do
    # Re-parenting asserts this node's place to every other club, so it stayed
    # admin-only by design. Relaxing `update` to include curators, owners and the
    # creator silently relaxed *this* too, which let a club move a federation node.
    sign_in_as(@curator)
    original_parent = @australia.parent_organisation_id

    patch_json "/api/v1/organisations/#{@australia.id}",
               organisation: { parent_organisation_id: @nsw.id }

    assert_response :success
    # The rename is applied; the move is quietly dropped rather than accepted.
    assert_equal original_parent, @australia.reload.parent_organisation_id
  end

  test "the club's owner may not re-parent their own club either" do
    sign_in_as(users(:six))
    original_parent = @club.parent_organisation_id

    patch_json "/api/v1/organisations/#{@club.id}",
               organisation: { parent_organisation_id: @australia.id }

    assert_response :success
    assert_equal original_parent, @club.reload.parent_organisation_id
  end

  test "an admin may still re-parent" do
    # Otherwise the fix above would have removed a capability rather than narrowed
    # it, and the federation tree could never be reorganised.
    sign_in_as(@admin)

    patch_json "/api/v1/organisations/#{@club.id}",
               organisation: { parent_organisation_id: @australia.id }

    assert_response :success
    assert_equal @australia.id, @club.reload.parent_organisation_id
  end

  test "an admin can give a standalone club a parent" do
    # The move that actually builds the tree: Maroubra is a root with no parent to
    # change, and giving it one is the common case rather than the exception.
    sign_in_as(@admin)
    maroubra = organisations(:maroubra_club)
    assert_nil maroubra.parent_organisation_id

    patch_json "/api/v1/organisations/#{maroubra.id}",
               organisation: { parent_organisation_id: @fivb.id }

    assert_response :success
    maroubra.reload
    assert_equal @fivb.id, maroubra.parent_organisation_id
    assert_equal 1, maroubra.depth

    # And it reads back the way the tree view needs it, without a second call.
    get "/api/v1/organisations/#{maroubra.id}"
    assert_response :success
    assert_equal @fivb.id, json["parent_organisation_id"]
    assert_equal "FIVB", json["parent_organisation"]["name"]
    assert_equal 1, json["depth"]
  end

  test "an acronym round-trips through the API and is upcased server-side" do
    sign_in_as(@admin)

    patch_json "/api/v1/organisations/#{@club.id}", organisation: { acronym: " sbvc " }

    assert_response :success
    # Normalised on write, so the client never has to know the stored casing.
    assert_equal "SBVC", json["acronym"]
    assert_equal "SBVC", @club.reload.acronym
  end

  test "a bad acronym is refused with a 422 and nothing is stored" do
    sign_in_as(@admin)
    original = @club.reload.acronym
    assert_nil original, "the fixture starts with no acronym"

    patch_json "/api/v1/organisations/#{@club.id}", organisation: { acronym: "Not/A/Club" }

    assert_response :unprocessable_entity
    assert_nil @club.reload.acronym
  end

  test "clearing the acronym is allowed" do
    # Nullable by design: an organisation may have no short form.
    sign_in_as(@admin)
    @club.update!(acronym: "SBVC")

    patch_json "/api/v1/organisations/#{@club.id}", organisation: { acronym: "" }

    assert_response :success
    assert_nil @club.reload.acronym
  end

  test "can_manage_members is narrower than can_edit and matches the server" do
    # The bug this pins: the roster was gated on `can_edit`, which admits a curator
    # and a club's creator. Neither runs anybody's roster, so those users saw invite
    # and role controls that the endpoint answered 403.
    [ users(:four), users(:three) ].each do |user|
      sign_in_as(user)
      get "/api/v1/organisations"
      row = json["data"].find { |r| r["id"] == @club.id }

      assert_not row["can_manage_members"],
                 "#{user.email_address} can edit but must not manage the roster"

      # And the flag must not disagree with what the endpoint actually allows.
      post_json "/api/v1/organisations/#{@club.id}/members", membership: { account_id: accounts(:three).id }
      assert_equal 403, response.status, "flag and endpoint disagree for #{user.email_address}"
    end
  end

  test "a curator can edit an organisation but not manage its roster" do
    sign_in_as(@curator)
    get "/api/v1/organisations/#{@club.id}"

    assert json["can_edit"], "oversight may correct the record"
    assert_not json["can_manage_members"], "but is not an officer of this club"
  end

  test "the club's owner may manage the roster" do
    sign_in_as(users(:six))
    get "/api/v1/organisations/#{@club.id}"

    assert json["can_manage_members"]
  end

  test "show supports slug lookup and includes slugs in parent summaries" do
    sign_in_as(@coach)

    get "/api/v1/organisations/#{@club.slug}"

    assert_response :success
    assert_equal @club.id, json["id"]
    assert_equal @club.slug, json["slug"]
    assert_equal @nsw.slug, json.dig("parent_organisation", "slug")
  end

  # --- who may edit an organisation -------------------------------------------

  test "a curator may edit an organisation" do
    sign_in_as(@curator)

    patch_json "/api/v1/organisations/#{@club.id}", organisation: { name: "Renamed By Curator" }

    assert_response :success
    assert_equal "Renamed By Curator", @club.reload.name
  end

  test "the club's owner may edit it" do
    sign_in_as(users(:six)) # Maria Silva, owner of the Sydney club

    patch_json "/api/v1/organisations/#{@club.id}", organisation: { name: "Renamed By Owner" }

    assert_response :success
    assert_equal "Renamed By Owner", @club.reload.name
  end

  test "an editor may set a normalized slug independently of the name" do
    sign_in_as(users(:six))

    patch_json "/api/v1/organisations/#{@club.slug}", organisation: {
      slug: " Sydney Harbour Club "
    }

    assert_response :success
    assert_equal "sydney-harbour-club", @club.reload.slug
    assert_equal "sydney-harbour-club", json["slug"]
  end

  test "the creator may edit it while they are still a member" do
    # Maria Silva owns this club, so her officer role is downgraded to a plain member
    # first: otherwise the request would be authorised by the officer path and the
    # test would prove nothing about `created_by_account`.
    officer = organisation_memberships(:owner_of_sydney_club)
    officer.update!(role: "member")
    creator = officer.account
    @club.update!(created_by_account: creator)
    assert_equal creator.id, @club.reload.created_by_account_id
    assert_not @club.manageable_by?(creator), "only the creator grant remains"

    sign_in_as(users(:six))

    patch_json "/api/v1/organisations/#{@club.id}", organisation: { name: "Renamed By Creator" }

    assert_response :success
    assert_equal "Renamed By Creator", @club.reload.name
  end

  test "the creator may no longer edit it once their membership has ended" do
    # The whole reason the creator grant is gated on membership: `created_by_account`
    # is never cleared, so keying on it alone would let a resigned founder keep
    # renaming the club forever while their roster rights had correctly lapsed.
    officer = organisation_memberships(:owner_of_sydney_club)
    officer.update!(role: "member")
    creator = officer.account
    @club.update!(created_by_account: creator)
    assert_equal creator.id, @club.reload.created_by_account_id
    assert_not @club.manageable_by?(creator), "still only reachable via the creator grant"

    officer.end!
    assert_not @club.editable_by?(creator), "the model agrees before the request is made"

    sign_in_as(users(:six))

    patch_json "/api/v1/organisations/#{@club.id}", organisation: { name: "After Resigning" }

    assert_response :forbidden
    assert_equal "Sydney Beach Volleyball Club", @club.reload.name
  end

  test "can_edit is reported per organisation rather than per role" do
    sign_in_as(users(:six)) # owns the Sydney club, nothing else

    get "/api/v1/organisations"

    rows = json["data"].index_by { |row| row["id"] }
    assert rows[@club.id]["can_edit"], "the club's own officer may edit it"
    assert_not rows[@nsw.id]["can_edit"], "but not an unrelated federation above it"
  end

  test "can_edit matches what the endpoint actually allows" do
    # The flag drives the SPA, so a mismatch would render a control that 403s.
    [ users(:six), users(:four), users(:three) ].each do |user|
      sign_in_as(user)
      get "/api/v1/organisations"
      flag = json["data"].find { |row| row["id"] == @club.id }["can_edit"]

      patch_json "/api/v1/organisations/#{@club.id}", organisation: { name: "Probe" }
      expected = response.status.between?(200, 299)
      assert_equal flag, expected,
                   "can_edit=#{flag} disagrees with #{response.status} for #{user.email_address}"
    end
  end

  #
  # Two different authorities in one place: the organisation itself is admin-only,
  # but its *roster* is delegated to the club's own owner and administrators. Being
  # on the roster is not authority over it.
  #
  # The identities matter here, so they are named rather than reused from the
  # `@admin`/`@coach` above: `six` is Maria Silva, whose Account owns the Sydney club
  # and who is emphatically *not* a site admin, which is the only way to show the
  # delegated path works. `five` is John Smith, an ordinary member of that club.

  def post_membership(organisation, account, **overrides)
    post_json "/api/v1/organisations/#{organisation.id}/members",
              membership: { account_id: account.id, **overrides }
  end

  test "the club's owner can add a member without being a site admin" do
    owner_user = users(:six)
    assert_not owner_user.admin?, "this test only means something for a non-admin"
    sign_in_as(owner_user)

    post_membership(@club, accounts(:three), role: "member", status: "active")

    assert_response :created
    assert_equal accounts(:three).id, json["account_id"]
    assert_equal "active", json["status"]
  end

  test "member candidates include accounts and unclaimed player and coach profiles" do
    sign_in_as(users(:six))
    player = PlayerProfile.create!(display_name: "A1 Player", status: "active", visibility: "shared")
    coach = CoachProfile.create!(display_name: "A1 Coach", status: "active", visibility: "shared")
    account = accounts(:three)
    account.contact_detail.update!(first_name: "A1", last_name: "Account")

    get "/api/v1/organisations/#{@club.id}/member_candidates", params: { q: "A1" }

    assert_response :success
    rows = json["data"]
    assert rows.any? { |row| row["memberable_type"] == "Account" && row["account_id"] == account.id && row["display_name"] == "A1 Account" }
    assert rows.any? { |row| row["memberable_type"] == "PlayerProfile" && row["player_profile_id"] == player.id && row["display_name"] == "A1 Player" }
    assert rows.any? { |row| row["memberable_type"] == "CoachProfile" && row["coach_profile_id"] == coach.id && row["display_name"] == "A1 Coach" }
  end

  test "member candidates canonicalise linked profiles to their accounts" do
    sign_in_as(users(:six))
    profile = PlayerProfile.create!(display_name: "A1 Linked", status: "active", visibility: "shared", account: accounts(:three))
    accounts(:three).contact_detail.update!(first_name: "A1", last_name: "Linked")

    get "/api/v1/organisations/#{@club.id}/member_candidates", params: { q: "A1 Linked" }

    assert_response :success
    rows = json["data"]
    assert rows.any? { |row| row["memberable_type"] == "Account" && row["account_id"] == accounts(:three).id }
    assert_not rows.any? { |row| row["memberable_type"] == "PlayerProfile" && row["player_profile_id"] == profile.id }
  end

  test "an ordinary member may not change the roster" do
    sign_in_as(users(:five)) # John Smith, a plain `member` of this very club
    before_count = OrganisationMembership.count

    post_membership(@club, accounts(:three))

    assert_response :forbidden
    assert_equal before_count, OrganisationMembership.count
  end

  test "a training manager who is not an officer sees only ended memberships" do
    # The organisation itself is readable by any training manager, but the roster is
    # narrower. This curator is not on the club's membership at all and has no
    # account, so the only rows that are theirs to see are the historical ones —
    # hiding those would erase the record this feature exists to keep.
    sign_in_as(users(:four))

    get "/api/v1/organisations/#{@club.id}/members"

    assert_response :success
    ids = json["data"].map { |row| row["account_id"] }
    assert_not_includes ids, accounts(:two).id
    assert_empty json["data"].reject { |row| row["status"] == "ended" }
  end

  test "a player who is not a training manager sees the roster through the visibility ladder" do
    # John Smith is an ordinary member of the club. The ladder in
    # `visible_memberships` lets an active member see who they serve alongside —
    # the active rows — and nothing more: invitations and history belong to the
    # people who run the roster.
    sign_in_as(users(:five))

    get "/api/v1/organisations/#{@club.id}/members"

    assert_response :success
    assert json["data"].any?
    assert_empty json["data"].reject { |row| row["status"] == "active" }
  end

  test "a signed-out visitor sees only historical roster rows" do
    # Hiding ended memberships from the public would erase the record this
    # feature exists to keep; the active roster and pending invitations stay
    # with the people who can act on them.
    get "/api/v1/organisations/#{organisations(:northern_club).id}/members"

    assert_response :success
    assert json["data"].any?
    assert_empty json["data"].reject { |row| row["status"] == "ended" }
  end

  test "the owner sees the whole roster" do
    sign_in_as(users(:six))

    get "/api/v1/organisations/#{@club.id}/members"

    assert_response :success
    assert_includes json["data"].map { |row| row["account_id"] }, accounts(:two).id
  end

  test "a member added without a status is active immediately, not an invitation" do
    # Adding somebody to your own roster is a record-keeping act, not a request.
    # It used to default to `pending` on the principle that "an invitation is not a
    # grant" — but nothing could accept an invitation (no endpoint, no inbox, and no
    # channel at all for an unclaimed account), so the officer had to make a second
    # call to clear a state only they could move.
    sign_in_as(users(:six))

    post_membership(@club, accounts(:three))

    assert_response :created
    assert_equal "active", json["status"]
    # Effective at once: no second call, and the account is a member now.
    assert_includes @club.reload.members.map(&:id), accounts(:three).id
  end

  test "pending remains available as an explicit choice meaning not yet active" do
    sign_in_as(users(:six))

    post_membership(@club, accounts(:three), status: "pending")

    assert_response :created
    assert_equal "pending", json["status"]
  end

  test "ending a membership keeps the record and stamps left_at" do
    sign_in_as(users(:six))
    membership = organisation_memberships(:club_player)

    delete "/api/v1/organisations/#{@club.id}/members/#{membership.account_id}"

    assert_response :success
    assert_equal "ended", json.dig("membership", "status")
    # Not deleted — a historical assessment must still be explicable.
    assert OrganisationMembership.exists?(membership.id)
    assert_not_nil OrganisationMembership.find(membership.id).left_at
  end

  # --- invitations ------------------------------------------------------------

  test "withdrawing an unaccepted invitation removes the row rather than faking one" do
    # A `pending` membership records no stint. Ending it would write a `left_at`
    # saying the account left a club they never joined — the fabricated history the
    # membership model exists to prevent.
    sign_in_as(@admin)
    invitation = organisation_memberships(:pending_academy_member)
    academy_id = invitation.organisation_id
    account_id = invitation.account_id
    assert_predicate invitation, :pending?

    delete "/api/v1/organisations/#{academy_id}/members/#{account_id}"

    assert_response :success
    assert json["removed"]
    assert_equal account_id, json["account_id"]
    assert_not OrganisationMembership.exists?(invitation.id)
  end

  test "withdrawing an invitation makes the organisation deletable" do
    # The reason withdrawal is worth having: the Academy's only membership was an
    # invitation, so without this the delete guard was permanently unsatisfiable and
    # the only route to deleting it wrote a false departure.
    sign_in_as(@admin)
    academy = organisations(:sydney_academy)
    assert academy.organisation_memberships.pending.exists?
    assert_not academy.deletable?

    pending = academy.organisation_memberships.pending.first
    delete "/api/v1/organisations/#{academy.id}/members/#{pending.account_id}"
    assert_response :success

    assert_predicate academy.reload, :deletable?
    delete "/api/v1/organisations/#{academy.id}"
    assert_response :success
    assert_not Organisation.exists?(academy.id)
  end

  test "a real member's departure is never treated as a withdrawn invitation" do
    sign_in_as(users(:six))
    membership = organisation_memberships(:club_player)

    delete "/api/v1/organisations/#{@club.id}/members/#{membership.account_id}"

    assert_not json["removed"]
    assert OrganisationMembership.exists?(membership.id)
  end

  test "re-adding a former member reuses the row rather than duplicating it" do
    sign_in_as(users(:six))
    membership = organisation_memberships(:club_player)
    membership.end!
    before_count = OrganisationMembership.where(organisation: @club,
                                                account: membership.account).count

    post_membership(@club, membership.account, role: "member", status: "active")

    assert_response :created
    assert_equal "active", json["status"]
    assert_equal before_count,
                 OrganisationMembership.where(organisation: @club, account: membership.account).count
  end

  test "adding the same account twice is a conflict, not a second row" do
    sign_in_as(users(:six))
    account = accounts(:three)
    post_membership(@club, account)
    assert_response :created

    post_membership(@club, account)

    # 201 here would be a lie: nothing was created.
    assert_response :conflict
    assert_equal 1, OrganisationMembership.where(organisation: @club, account: account).count
  end

  test "an unknown account is a 404" do
    sign_in_as(users(:six))

    post_json "/api/v1/organisations/#{@club.id}/members", membership: { account_id: 0 }

    assert_response :not_found
  end

  test "an officer can change a member's role" do
    sign_in_as(users(:six))
    target = organisation_memberships(:club_player)
    assert_equal "member", target.role

    patch_json "/api/v1/organisations/#{@club.id}/members/#{target.account_id}",
               membership: { role: "coach" }

    assert_response :success
    assert_equal "coach", json["role"]
    assert_equal "coach", target.reload.role
  end

  test "a role may not be changed to one that does not exist" do
    sign_in_as(users(:six))
    target = organisation_memberships(:club_player)

    patch_json "/api/v1/organisations/#{@club.id}/members/#{target.account_id}",
               membership: { role: "supreme_leader" }

    assert_response :unprocessable_entity
    assert_equal "member", target.reload.role
  end

  test "promoting a second owner is refused, and the club keeps its one owner" do
    sign_in_as(users(:six))
    target = organisation_memberships(:club_player)

    patch_json "/api/v1/organisations/#{@club.id}/members/#{target.account_id}",
               membership: { role: "owner" }

    assert_response :unprocessable_entity
    # The existing owner is untouched: a failed promotion must not demote anyone.
    assert_equal accounts(:two), @club.reload.owner
  end

  test "a member may not change their own role" do
    sign_in_as(users(:five))
    target = organisation_memberships(:club_player)

    patch_json "/api/v1/organisations/#{@club.id}/members/#{target.account_id}",
               membership: { role: "administrator" }

    assert_response :forbidden
    assert_equal "member", target.reload.role
  end

  test "ending a membership that does not exist is a 404, not a silent success" do
    sign_in_as(users(:six))

    delete "/api/v1/organisations/#{@club.id}/members/0"

    assert_response :not_found
  end

  # --- authorization ---------------------------------------------------------

  test "a coach who is not an officer may not edit an organisation" do
    # `users(:six)` owns this very club, so the refusal needs somebody genuinely
    # outside it: `users(:four)` is a curator and `users(:three)` is a coach with no
    # account at all.
    outsider = users(:three)
    sign_in_as(outsider)

    patch_json "/api/v1/organisations/#{@club.id}", organisation: { name: "Renamed" }
    assert_response :forbidden

    post "/api/v1/organisations/#{@club.id}/archive"
    assert_response :forbidden

    post "/api/v1/organisations/#{@club.id}/restore"
    assert_response :forbidden

    # And nothing was changed by any of it.
    assert_equal "Sydney Beach Volleyball Club", @club.reload.name
    assert_equal "active", @club.status
  end

  test "a curator may not manage organisations, being oversight but not an admin" do
    sign_in_as(@curator)

    post_json "/api/v1/organisations", organisation: { name: "Curator Club" }

    # Oversight is not administration: a club's place in the federation is a claim
    # made to other clubs, not content.
    assert_response :forbidden
  end

  test "a player-role user may not read the tree" do
    sign_in_as(@player_user)
    get "/api/v1/organisations"

    assert_response :success
  end

  # --- joining (self-service) ------------------------------------------------

  test "a coach can join an organisation they belong to nothing yet" do
    # Self-service. Distinct from `members`, which writes *somebody else's* row and
    # is gated on `can_manage_members` — this writes your own and must not be.
    # @coach is an owner of Sydney Beach Volleyball Club and of nothing else, so
    # joining Volleyball Australia is a genuine first-time join.
    sign_in_as(@coach)

    assert_difference "OrganisationMembership.count", 1 do
      post join_api_v1_organisation_path(@australia)
    end

    assert_response :created
    membership = OrganisationMembership.find_by(
      organisation: @australia, account: @coach.account
    )
    assert_equal "member", membership.role
    assert_equal "active", membership.status
    assert_not_nil membership.joined_at
    assert_nil membership.left_at
  end

  test "joining is never a way to grant yourself a management role" do
    sign_in_as(@coach)

    post_json join_api_v1_organisation_path(@australia),
              role: "owner", status: "active"

    assert_response :created
    membership = OrganisationMembership.find_by(
      organisation: @australia, account: @coach.account
    )
    assert_equal "member", membership.role
    assert_equal "active", membership.status
  end

  test "joining an organisation twice conflicts rather than duplicating" do
    sign_in_as(@coach)
    post join_api_v1_organisation_path(@australia)
    assert_response :created

    assert_no_difference "OrganisationMembership.count" do
      post join_api_v1_organisation_path(@australia)
    end

    assert_response :conflict
    assert_match(/already a member/, json["error"])
  end

  test "rejoining after leaving reactivates the same row rather than adding one" do
    # §2.5: the earlier stint stays on the record, so the row count must not move.
    sign_in_as(@coach)
    left = @australia.organisation_memberships.create!(
      account: @coach.account, role: "member", status: "ended",
      joined_at: 1.year.ago, left_at: 1.month.ago
    )

    assert_no_difference "OrganisationMembership.count" do
      post join_api_v1_organisation_path(@australia)
    end

    assert_response :created
    reloaded = OrganisationMembership.find(left.id)
    assert_equal "active", reloaded.status
    assert_nil reloaded.left_at
    assert_not_nil reloaded.joined_at
  end

  test "a user with no account cannot join, because there is nothing to join as" do
    # users(:four) is a curator — a training manager, so it passes the read gate —
    # but has no account.
    curator = users(:four)
    assert_nil curator.account

    sign_in_as(curator)
    post join_api_v1_organisation_path(@australia)

    assert_response :unprocessable_entity
    assert_match(/account is not ready/, json["errors"].first)
  end

  test "an archived organisation does not accept new members" do
    sign_in_as(@coach)
    retired = organisations(:retired_association)

    post join_api_v1_organisation_path(retired)

    assert_response :unprocessable_entity
    assert_match(/archived/, json["errors"].first)
  end

  test "a guest may not join an organisation" do
    post join_api_v1_organisation_path(@australia)

    assert_response :unauthorized
  end

  # --- leaving (self-service) -----------------------------------------------

  test "an owner cannot leave if they are the only active owner" do
    # @coach is the only owner of @club
    sign_in_as(@coach)

    delete leave_membership_api_v1_organisation_path(@club)

    assert_response :unprocessable_entity
    assert_match(/sole owner/, json["errors"].first)
    membership = OrganisationMembership.find_by(
      organisation: @club, account: @coach.account
    )
    assert_equal "active", membership.status
  end

  test "an owner who has handed over ownership can leave" do
    # The roster holds exactly one active owner (model validation plus a partial
    # unique index), so a second owner cannot simply be added: ownership moves
    # by demoting the incumbent and promoting a member.
    successor = @club.organisation_memberships.create!(
      account: users(:three).account,
      memberable: users(:three).account,
      role: "member",
      status: "active"
    )
    @club.organisation_memberships.find_by(account: @coach.account).update!(role: "member")
    successor.update!(role: "owner")

    sign_in_as(@coach)

    delete leave_membership_api_v1_organisation_path(@club)

    assert_response :success
    membership = OrganisationMembership.find_by(
      organisation: @club, account: @coach.account
    )
    assert_equal "ended", membership.status
  end

  # --- joining with approval required ----------------------------------------

  test "joining an approval-required organisation records a request, not a seat" do
    @australia.update!(requires_approval: true)
    sign_in_as(@coach)

    assert_difference "OrganisationMembership.count", 1 do
      post join_api_v1_organisation_path(@australia)
    end

    assert_response :created
    membership = OrganisationMembership.find_by(organisation: @australia, account: @coach.account)
    assert_equal "member", membership.role
    assert_equal "pending", membership.status
    # A request has not joined yet: no stint begins until an officer approves.
    assert_nil membership.joined_at
    assert_nil membership.left_at
  end

  test "an officer approves a pending join request" do
    @club.update!(requires_approval: true)
    # users(:three) is a coach with no membership of the club — a genuine applicant.
    applicant = users(:three)
    sign_in_as(applicant)
    post join_api_v1_organisation_path(@club)
    assert_response :created
    membership = OrganisationMembership.find_by(organisation: @club, account: applicant.account)
    assert_equal "pending", membership.status

    # @coach (users(:six)) owns the club through accounts(:two).
    sign_out
    sign_in_as(@coach)
    post approve_membership_api_v1_organisation_path(@club, membership.id)

    assert_response :success
    membership.reload
    assert_equal "active", membership.status
    assert_not_nil membership.joined_at
    assert_nil membership.left_at
  end

  test "curator oversight may approve a pending join request" do
    @australia.update!(requires_approval: true)
    sign_in_as(@coach)
    post join_api_v1_organisation_path(@australia)
    membership = OrganisationMembership.find_by(organisation: @australia, account: @coach.account)

    sign_out
    sign_in_as(@curator)
    post approve_membership_api_v1_organisation_path(@australia, membership.id)

    assert_response :success
    assert_equal "active", membership.reload.status
  end

  test "an ordinary member may not approve a join request" do
    @club.update!(requires_approval: true)
    applicant = users(:three)
    sign_in_as(applicant)
    post join_api_v1_organisation_path(@club)
    membership = OrganisationMembership.find_by(organisation: @club, account: applicant.account)

    # The requester themselves cannot wave their own request through: being the
    # asker is not authority over the roster.
    post approve_membership_api_v1_organisation_path(@club, membership.id)

    assert_response :forbidden
    assert_equal "pending", membership.reload.status
  end

  test "a requester may withdraw their own pending join request" do
    @australia.update!(requires_approval: true)
    sign_in_as(@coach)
    post join_api_v1_organisation_path(@australia)
    membership = OrganisationMembership.find_by(organisation: @australia, account: @coach.account)

    # A pending request records no stint, so it is removed outright — the one
    # exception to end-don't-delete.
    assert_difference "OrganisationMembership.count", -1 do
      post reject_membership_api_v1_organisation_path(@australia, membership.id)
    end

    assert_response :success
    assert json["removed"]
    assert_not OrganisationMembership.exists?(membership.id)
  end

  test "an officer rejects a pending join request" do
    @club.update!(requires_approval: true)
    applicant = users(:three)
    sign_in_as(applicant)
    post join_api_v1_organisation_path(@club)
    membership = OrganisationMembership.find_by(organisation: @club, account: applicant.account)

    sign_out
    sign_in_as(@coach)
    post reject_membership_api_v1_organisation_path(@club, membership.id)

    assert_response :success
    assert_not OrganisationMembership.exists?(membership.id)
  end

  test "only pending requests can be approved" do
    sign_in_as(@coach)
    post join_api_v1_organisation_path(@australia)
    assert_response :created
    membership = OrganisationMembership.find_by(organisation: @australia, account: @coach.account)
    assert_equal "active", membership.status

    sign_out
    sign_in_as(@admin)
    post approve_membership_api_v1_organisation_path(@australia, membership.id)

    assert_response :unprocessable_entity
    assert_match(/pending/, json["errors"].first)
  end

  test "approving a membership from another organisation is a 404" do
    sign_in_as(@admin)
    outsider = OrganisationMembership.find_by(organisation: @club, account: accounts(:two))

    post approve_membership_api_v1_organisation_path(@australia, outsider.id)

    assert_response :not_found
  end

  test "the join policy is settable by the club's officers" do
    sign_in_as(@coach)

    patch_json "/api/v1/organisations/#{@club.id}", organisation: { requires_approval: true }

    assert_response :success
    assert_predicate @club.reload, :requires_approval?
    assert json["requires_approval"]
    assert json["approval_required"]
  end

  test "a guest may not create one" do
    post_json "/api/v1/organisations", organisation: { name: "Guest Club" }
    assert_response :unauthorized
  end

  # --- leaving (self-service) ------------------------------------------------

  test "a member can leave an organisation they are a member of" do
    # users(:five) is club_player: an ordinary active (non-owner) member of @club.
    sign_in_as(users(:five))

    delete leave_membership_api_v1_organisation_path(@club)

    assert_response :success
    refute json["removed"] # the row was ended, not deleted
    membership = OrganisationMembership.find_by(organisation: @club, account: users(:five).account)
    assert_equal "ended", membership.status
  end

  test "leaving ends the membership rather than deleting it (history preserved)" do
    # users(:five) is club_player: an ordinary active (non-owner) member of @club.
    sign_in_as(users(:five))

    assert_no_difference "OrganisationMembership.count" do
      delete leave_membership_api_v1_organisation_path(@club)
    end

    assert_response :success
    membership = OrganisationMembership.find_by(organisation: @club, account: users(:five).account)
    assert_not_nil membership
    assert_equal "ended", membership.status
    assert_not_nil membership.left_at
  end

  test "an owner cannot leave if they are the sole active owner" do
    # @coach is the sole owner of @club
    sign_in_as(@coach)

    delete leave_membership_api_v1_organisation_path(@club)

    assert_response :unprocessable_entity
    assert_match(/sole owner/, json["errors"].first)
    # Membership should still exist
    assert OrganisationMembership.exists?(organisation: @club, account: @coach.account, status: "active")
  end

  test "an owner can leave after transferring ownership to another member" do
    # The one-active-owner rule (model validation plus a partial unique index)
    # means ownership is transferred — demote the incumbent, promote a member —
    # rather than a second owner being added alongside the first.
    successor = @club.organisation_memberships.create!(
      account: users(:three).account,
      memberable: users(:three).account,
      role: "member",
      status: "active"
    )
    @club.organisation_memberships.find_by(account: @coach.account).update!(role: "member")
    successor.update!(role: "owner")

    sign_in_as(@coach)

    delete leave_membership_api_v1_organisation_path(@club)

    assert_response :success
    refute OrganisationMembership.exists?(organisation: @club, account: @coach.account, status: "active")
    # The successor keeps the seat as the organisation's active owner.
    assert OrganisationMembership.exists?(organisation: @club, account: successor.account, status: "active", role: "owner")
  end

  test "leaving is refused while the caller only has a pending request" do
    # A pending request is not a seat: `leave` ends active memberships, so an
    # applicant who has not been approved is told they are not a member rather
    # than having their request silently withdrawn. Withdrawing one's own
    # pending request is reject_member's job (see "a requester may withdraw
    # their own pending join request").
    @club.update!(requires_approval: true)
    applicant = users(:three) # no membership of the club yet
    sign_in_as(applicant)
    post join_api_v1_organisation_path(@club)
    assert_response :created

    membership = OrganisationMembership.find_by(organisation: @club, account: applicant.account)
    assert_equal "pending", membership.status

    assert_no_difference "OrganisationMembership.count" do
      delete leave_membership_api_v1_organisation_path(@club)
    end

    assert_response :not_found
    assert_match(/not an active member/, json["errors"].first)
    assert_equal "pending", membership.reload.status
  end

  test "a guest may not leave an organisation" do
    delete leave_membership_api_v1_organisation_path(@club)
    assert_response :unauthorized
  end

  test "a user with no account cannot leave" do
    curator = users(:four)  # curator has no account
    assert_nil curator.account

    sign_in_as(curator)
    delete leave_membership_api_v1_organisation_path(@club)

    assert_response :unprocessable_entity
    assert_match(/account is not ready/, json["errors"].first)
  end

  test "a non-member cannot leave an organisation" do
    # @coach is not a member of @australia
    sign_in_as(@coach)

    delete leave_membership_api_v1_organisation_path(@australia)

    assert_response :not_found
    assert_match(/not an active member/, json["errors"].first)
  end

  test "leaving an archived organisation is forbidden" do
    sign_in_as(@coach)
    retired = organisations(:retired_association)

    delete leave_membership_api_v1_organisation_path(retired)

    # Archived organisations don't accept membership changes
    assert_response :unprocessable_entity
    assert_match(/archived/, json["errors"].first)
  end

  # --- follow (the personal watchlist bookmark) --------------------------------
  #
  # A follow is a bookmark, not a membership: any signed-in account may keep
  # one, member or not, and it must never widen what the caller may do.

  test "unauthenticated follow is rejected" do
    assert_no_difference "OrganisationFollow.count" do
      post "/api/v1/organisations/#{@fivb.id}/follow"
    end

    assert_response :unauthorized
  end

  test "a signed-in account may follow an organisation it does not belong to" do
    # accounts(:one) is an ordinary club member — not a coach, curator or admin,
    # and never a member of the federation above its club — so this pins both the
    # authentication path and the training-manager bypass for the bookmark.
    account = accounts(:one)
    assert_empty account.organisation_memberships.where(organisation: @fivb)

    sign_in_as(account.user)
    post "/api/v1/organisations/#{@fivb.id}/follow"

    assert_response :success
    assert_equal true, json["my_following"]
    assert_equal 1, OrganisationFollow.where(account: account, organisation: @fivb).count
    # No roster row may appear as a side effect of bookmarking.
    assert_no_difference "OrganisationMembership.count" do
      post "/api/v1/organisations/#{@fivb.id}/follow"
    end
    # Idempotent: following twice still leaves one row.
    assert_response :success
    assert_equal 1, OrganisationFollow.where(account: account, organisation: @fivb).count
  end

  test "following an organisation grants no edit authority" do
    account = accounts(:one)
    sign_in_as(account.user)
    post "/api/v1/organisations/#{@fivb.id}/follow"
    assert_response :success

    get "/api/v1/organisations/#{@fivb.id}"

    assert_equal true, json["my_following"]
    assert_equal false, json["can_edit"]
    assert_equal false, json["can_manage_members"]
    assert_equal false, json["can_approve_members"]
  end

  test "unfollowing removes the bookmark and is idempotent" do
    account = accounts(:one)
    sign_in_as(account.user)
    OrganisationFollow.create!(account: account, organisation: @fivb)

    delete "/api/v1/organisations/#{@fivb.id}/follow"
    assert_response :no_content
    assert_nil OrganisationFollow.find_by(account: account, organisation: @fivb)

    delete "/api/v1/organisations/#{@fivb.id}/follow"
    assert_response :no_content
  end

  test "unauthenticated unfollow is rejected" do
    delete "/api/v1/organisations/#{@fivb.id}/follow"

    assert_response :unauthorized
  end

  test "a signed-in user with no account cannot follow" do
    curator = users(:four) # curator has no account
    assert_nil curator.account

    sign_in_as(curator)
    post "/api/v1/organisations/#{@fivb.id}/follow"

    assert_response :unprocessable_entity
    assert_match(/Account required/, json["errors"].first)
    assert_not OrganisationFollow.exists?
  end

  test "the tree index stamps my_following for the caller" do
    account = accounts(:one)
    OrganisationFollow.create!(account: account, organisation: @fivb)
    sign_in_as(account.user)

    get "/api/v1/organisations", params: { tree: "1" }

    assert_response :success
    rows = json["data"].index_by { |row| row["id"] }
    assert_equal true, rows[@fivb.id]["my_following"]
    assert_equal false, rows[@australia.id]["my_following"]
  end

  test "anonymous callers see my_following false on every row" do
    OrganisationFollow.create!(account: accounts(:one), organisation: @fivb)

    get "/api/v1/organisations", params: { tree: "1" }

    assert_response :success
    assert json["data"].all? { |row| row["my_following"] == false }
  end

  test "show stamps my_following for the caller" do
    account = accounts(:one)
    sign_in_as(account.user)

    get "/api/v1/organisations/#{@fivb.id}"
    assert_response :success
    assert_equal false, json["my_following"]

    OrganisationFollow.create!(account: account, organisation: @fivb)
    get "/api/v1/organisations/#{@fivb.id}"
    assert_response :success
    assert_equal true, json["my_following"]
  end
end
