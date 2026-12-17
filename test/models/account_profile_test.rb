require "test_helper"

class AccountProfileTest < ActiveSupport::TestCase
  setup do
    @account = accounts(:one)
    @player = player_profiles(:john_player)
    @profile = @account.create_account_profile!(profile_visibility: "public")
  end

  test "section visibility accepts JSON string keys and rejects friends" do
    @profile.section_visibility = { "training" => "public", "player" => "private" }
    assert @profile.valid?
    assert @profile.section_public?(:training)
    assert_not @profile.section_public?(:player)

    @profile.section_visibility = { "photos" => "friends" }
    assert_not @profile.valid?
    assert @profile.errors[:section_visibility].any?
  end

  test "player portfolio excludes private entries and respects section visibility" do
    public_entry = ProfileHistoryEntry.create!(player_profile: @player, kind: "team",
      title: "Public Team", visibility: "public")
    ProfileHistoryEntry.create!(player_profile: @player, kind: "team",
      title: "Private Team", visibility: "private")

    assert_equal [ public_entry.id ], @profile.player_portfolio.map { |entry| entry[:id] }
    @profile.update!(section_visibility: { "player" => "private" })
    assert_empty @profile.player_portfolio
    assert_equal 2, @profile.player_portfolio(@account.user).size
  end

  test "official tournaments are projections and training requires explicit opt in" do
    organisation = Organisation.create!(name: "Public Profile Org")
    tournament = Tournament.create!(name: "Public Profile Open", organisation: organisation,
      scope: "club", division_scheme: "letter", starts_at: 2.days.from_now,
      ends_at: 3.days.from_now, timezone: "UTC", created_by_account: @account,
      publication_state: "active")
    TournamentParticipation.create!(account: @account, tournament: tournament, role: "player")
    training_session_participants(:session_with_participants).update!(status: "attended")

    entries = @profile.player_portfolio
    tournament_entry = entries.find { |entry| entry[:id].to_s.start_with?("tournament-") }
    assert_equal "official", tournament_entry[:source]
    assert_equal 0, ProfileHistoryEntry.where(source: "official").count
    assert_not entries.any? { |entry| entry[:kind] == "training" }

    @profile.update!(section_visibility: { "training" => "public" })
    assert @profile.player_portfolio.any? { |entry| entry[:kind] == "training" && entry[:source] == "official" }
  end

  test "coach portfolio withholds player names until that player is public" do
    coach_profile = accounts(:two).create_account_profile!(profile_visibility: "public")
    @profile.update!(profile_visibility: "private")
    entry = coach_profile.coach_portfolio.find { |item| item[:id] == "coaching-#{player_coaches(:current).id}" }
    assert_equal "Coached player", entry[:title]
    assert_nil entry[:player_profile_id]

    @profile.update!(profile_visibility: "public")
    entry = coach_profile.coach_portfolio.find { |item| item[:id] == "coaching-#{player_coaches(:current).id}" }
    assert_equal "Coached #{@player.display_name}", entry[:title]
  end

  test "locations include only active public records without precise address or coordinates" do
    location = Location.create!(name: "Public Profile Beach", verification_status: "verified",
      verified_at: Time.current, source: "test", formatted_address: "1 Private Street",
      latitude: -33.0, longitude: 151.0)
    AccountLocation.create!(account: @account, location: location, role: "base", visibility: "public")
    AccountLocation.create!(account: @account, location: location, role: "origin", visibility: "friends")
    AccountLocation.create!(account: @account, location: location, role: "current", visibility: "private")

    locations = @profile.public_locations
    assert_equal 1, locations.size
    assert_equal "base", locations.first[:role]
    assert_equal "Public Profile Beach", locations.first[:location][:name]
    assert_not locations.first[:location].key?(:formatted_address)
    assert_not locations.first[:location].key?(:latitude)
  end

  test "dashboard totals reconcile with visible portfolio records" do
    ProfileHistoryEntry.create!(player_profile: @player, kind: "achievement",
      title: "Visible achievement", visibility: "public", starts_on: Date.new(2026, 1, 2))
    ProfileHistoryEntry.create!(player_profile: @player, kind: "achievement",
      title: "Hidden achievement", visibility: "private")

    dashboard = PublicProfileDashboard.new(profile: @profile).call
    assert_equal @profile.player_portfolio.size, dashboard[:player][:total]
    assert_equal 1, dashboard[:player][:self_reported]
    assert_equal 1, dashboard[:player][:by_kind]["achievement"]
    assert_equal 1, dashboard[:totals][:total]
  end

  # --- profile image limits ---------------------------------------------------

  test "an avatar above the size limit is refused" do
    @profile.avatar.attach(
      io: Rails.root.join("test/fixtures/files/sample.png").open,
      filename: "avatar.png",
      content_type: "image/png"
    )
    @profile.avatar.blob.update!(byte_size: ProfilePhoto::MAX_IMAGE_SIZE + 1)

    assert_not @profile.valid?
    assert_includes @profile.errors[:avatar], "must be smaller than 10 MB"
  end

  test "a cover image at exactly the size limit is accepted" do
    @profile.cover_image.attach(
      io: Rails.root.join("test/fixtures/files/sample.png").open,
      filename: "cover.png",
      content_type: "image/png"
    )
    @profile.cover_image.blob.update!(byte_size: ProfilePhoto::MAX_IMAGE_SIZE)

    assert @profile.valid?
  end
end
