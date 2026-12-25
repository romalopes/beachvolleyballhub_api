require "test_helper"

# PlayingSchedule endpoints (IDENTITY-293): ownership-scoped access for Group
# and Organisation schedules, the weekly grid read, and the caller's own
# availability write/withdraw. Capacity lifecycle is covered in the second
# half of this file; the raw last-place race in the service race test.
class Api::V1::PlayingSchedulesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @group = groups(:u19_squad)
    @creator = accounts(:two)     # group owner
    @member = accounts(:one)      # active group member
    @outsider = create_account!(first_name: "Outsider")
    @organisation = organisations(:sydney_club)

    _, @creator_headers = sign_in_with_api_token(@creator.user)
    _, @member_headers = sign_in_with_api_token(@member.user)
    _, @outsider_headers = sign_in_with_api_token(@outsider.user)

    @monday = PlayingSchedule.week_start_for(Date.current)
    @next_week = @monday + 7
    @schedule = PlayingSchedule.create!(
      group: @group, created_by_account: @creator,
      title: "Weekly pick-up", starts_on: @monday
    )
    @org_schedule = PlayingSchedule.create!(
      organisation: @organisation, created_by_account: @creator,
      title: "Club night", starts_on: @monday
    )
  end

  test "an active member creates a group-owned schedule" do
    post "/api/v1/groups/#{@group.id}/playing_schedules",
         params: { playing_schedule: {
           title: "Sunday sessions", starts_on: @monday.iso8601,
           slot_minutes: 30, timezone: "Australia/Sydney",
           window_starts_at: "08:00", window_ends_at: "12:00", max_participants: 12
         } }.to_json,
         headers: @member_headers

    assert_response :created
    schedule = PlayingSchedule.find(json_body["playing_schedule"]["id"])
    assert_equal "Sunday sessions", schedule.title
    assert_equal @group.id, schedule.group_id
    assert_nil schedule.organisation_id
    assert_equal 30, schedule.slot_minutes
    assert_equal "Australia/Sydney", schedule.timezone
    assert_equal 12, schedule.max_participants
    assert_equal @member.id, schedule.created_by_account_id
    assert_equal true, json_body["playing_schedule"]["can_edit"]
  end

  test "a non-member cannot create or list a group's schedules" do
    post "/api/v1/groups/#{@group.id}/playing_schedules",
         params: { playing_schedule: { title: "Sneaky", starts_on: @monday.iso8601 } }.to_json,
         headers: @outsider_headers
    assert_response :not_found

    get "/api/v1/groups/#{@group.id}/playing_schedules", headers: @outsider_headers
    assert_response :not_found
  end

  test "an active organisation member creates an organisation-owned schedule" do
    post "/api/v1/organisations/#{@organisation.id}/playing_schedules",
         params: { playing_schedule: { title: "Club night", starts_on: @monday.iso8601 } }.to_json,
         headers: @member_headers

    assert_response :created
    schedule = PlayingSchedule.find(json_body["playing_schedule"]["id"])
    assert_equal @organisation.id, schedule.organisation_id
    assert_nil schedule.group_id
  end

  test "creation validates its input" do
    post "/api/v1/groups/#{@group.id}/playing_schedules",
         params: { playing_schedule: { title: "  ", starts_on: @monday.iso8601 } }.to_json,
         headers: @member_headers

    assert_response :unprocessable_entity
    assert json_body["errors"].any? { |message| message.downcase.include?("title") }
  end

  test "a member lists the group's schedules with participant state" do
    get "/api/v1/groups/#{@group.id}/playing_schedules", headers: @member_headers

    assert_response :success
    payloads = json_body["playing_schedules"]
    assert_equal [ @schedule.id ], payloads.map { |s| s["id"] }
    assert_equal "group", payloads.first["owner_type"]
    assert_equal @group.name, payloads.first["owner"]["name"]
    assert_equal 0, payloads.first["participants_count"]
    assert_equal false, payloads.first["is_full"]
  end

  test "the weekly grid is served in one request with slot aggregates" do
    mark_availability(@creator, @schedule, @monday, 1)
    put "/api/v1/playing_schedules/#{@schedule.id}/availability",
        params: { week: @monday.iso8601, slots: grid_slots(@schedule, @monday, 2) }.to_json,
        headers: @member_headers
    assert_response :success

    get "/api/v1/playing_schedules/#{@schedule.id}?week=#{@monday.iso8601}", headers: @member_headers

    assert_response :success
    payload = json_body["playing_schedule"]
    assert_equal 112, payload["slots"].size
    assert_equal @monday.iso8601, payload["week"]["start"]
    first_slot = payload["slots"].first
    assert_equal 2, first_slot["count"]
    assert_equal [ @creator.id, @member.id ].sort, first_slot["available"].map { |a| a["account_id"] }
    assert first_slot["available"].all? { |a| a["name"].present? }
    assert_equal 2, payload["slots"].count { |slot| slot["mine"] }
    assert_equal 2, payload["participants_count"]
  end

  test "navigation before the first week is clamped to it" do
    @schedule.update!(starts_on: @next_week)

    get "/api/v1/playing_schedules/#{@schedule.id}?week=2020-01-06", headers: @member_headers

    assert_response :success
    assert_equal @next_week.iso8601, json_body["playing_schedule"]["week"]["start"]
  end

  test "a non-member cannot read a schedule" do
    get "/api/v1/playing_schedules/#{@schedule.id}", headers: @outsider_headers
    assert_response :not_found
  end

  test "cross-owner access is hidden: a group-only member cannot read an organisation schedule" do
    group_only = create_account!(first_name: "GroupOnly")
    GroupMembership.create!(group: @group, account: group_only, memberable: group_only,
                            role: "member", status: "active", joined_at: Time.current)
    _, group_only_headers = sign_in_with_api_token(group_only.user)

    get "/api/v1/playing_schedules/#{@org_schedule.id}", headers: group_only_headers
    assert_response :not_found

    get "/api/v1/playing_schedules/#{@schedule.id}", headers: group_only_headers
    assert_response :success
  end

  test "marking availability is idempotent" do
    slots = grid_slots(@schedule, @monday, 2)
    put "/api/v1/playing_schedules/#{@schedule.id}/availability",
        params: { week: @monday.iso8601, slots: slots }.to_json,
        headers: @member_headers
    assert_response :success
    put "/api/v1/playing_schedules/#{@schedule.id}/availability",
        params: { week: @monday.iso8601, slots: slots }.to_json,
        headers: @member_headers
    assert_response :success

    assert_equal 2, @schedule.playing_availabilities.where(account_id: @member.id).count
  end

  test "an invented slot is refused" do
    put "/api/v1/playing_schedules/#{@schedule.id}/availability",
        params: { week: @monday.iso8601,
                  slots: [ { slot_date: @monday.iso8601, starts_at: Time.utc(2020, 1, 1, 3, 0).iso8601 } ] }.to_json,
        headers: @member_headers

    assert_response :unprocessable_entity
    assert json_body["errors"].any? { |message| message.include?("not part of this schedule") }
  end

  test "an unauthenticated request is unauthorized" do
    get "/api/v1/playing_schedules/#{@schedule.id}"
    assert_response :unauthorized
  end

  test "the API enforces the participant cap on a full schedule" do
    @schedule.update!(max_participants: 1)
    put "/api/v1/playing_schedules/#{@schedule.id}/availability",
        params: { week: @monday.iso8601, slots: grid_slots(@schedule, @monday, 1) }.to_json,
        headers: @creator_headers
    assert_response :success

    put "/api/v1/playing_schedules/#{@schedule.id}/availability",
        params: { week: @monday.iso8601, slots: grid_slots(@schedule, @monday, 1) }.to_json,
        headers: @member_headers

    assert_response :unprocessable_entity
    assert_equal "schedule_full", json_body["error_code"]
    assert json_body["errors"].first.include?("Schedule is full")
    assert_equal 1, json_body["participants_count"]
    assert_equal 1, @schedule.reload.participants_count
  end

  test "withdrawal frees the place and the next member can take it" do
    @schedule.update!(max_participants: 1)
    mark_availability(@creator, @schedule, @monday, 1)

    delete "/api/v1/playing_schedules/#{@schedule.id}/availability?week=#{@monday.iso8601}",
           headers: @creator_headers
    assert_response :success
    assert_equal 0, json_body["playing_schedule"]["participants_count"]

    put "/api/v1/playing_schedules/#{@schedule.id}/availability",
        params: { week: @monday.iso8601, slots: grid_slots(@schedule, @monday, 1) }.to_json,
        headers: @member_headers
    assert_response :success
    assert_equal 1, @schedule.reload.participants_count
    assert_equal @member.id, @schedule.playing_availabilities.sole.account_id
  end

  test "the cap can be raised but not lowered below the participant count" do
    @schedule.update!(max_participants: 1)
    mark_availability(@creator, @schedule, @monday, 1)
    mark_availability(@member, @schedule, @monday, 1)

    patch "/api/v1/playing_schedules/#{@schedule.id}",
          params: { playing_schedule: { max_participants: 5 } }.to_json,
          headers: @creator_headers
    assert_response :success
    assert_equal 5, json_body["playing_schedule"]["max_participants"]

    patch "/api/v1/playing_schedules/#{@schedule.id}",
          params: { playing_schedule: { max_participants: 1 } }.to_json,
          headers: @creator_headers
    assert_response :unprocessable_entity
    assert json_body["errors"].first.include?("current participants (2)")
  end

  test "a closed schedule refuses member changes but stays readable" do
    post "/api/v1/playing_schedules/#{@schedule.id}/close", headers: @creator_headers
    assert_response :success
    assert_equal "closed", json_body["playing_schedule"]["status"]

    put "/api/v1/playing_schedules/#{@schedule.id}/availability",
        params: { week: @monday.iso8601, slots: grid_slots(@schedule, @monday, 1) }.to_json,
        headers: @member_headers
    assert_response :unprocessable_entity
    assert_equal "Schedule is closed", json_body["errors"].first

    delete "/api/v1/playing_schedules/#{@schedule.id}/availability?week=#{@monday.iso8601}",
           headers: @member_headers
    assert_response :unprocessable_entity

    get "/api/v1/playing_schedules/#{@schedule.id}", headers: @member_headers
    assert_response :success

    post "/api/v1/playing_schedules/#{@schedule.id}/reopen", headers: @creator_headers
    assert_response :success
    assert_equal "open", json_body["playing_schedule"]["status"]
  end

  test "ordinary members cannot manage; the creator and owner-side managers can" do
    patch "/api/v1/playing_schedules/#{@schedule.id}",
          params: { playing_schedule: { title: "Not mine" } }.to_json,
          headers: @member_headers
    assert_response :forbidden

    post "/api/v1/playing_schedules/#{@schedule.id}/close", headers: @member_headers
    assert_response :forbidden

    patch "/api/v1/playing_schedules/#{@schedule.id}",
          params: { playing_schedule: { title: "Renamed" } }.to_json,
          headers: @creator_headers
    assert_response :success
    assert_equal "Renamed", json_body["playing_schedule"]["title"]
  end

  test "grid settings lock once members have responded" do
    mark_availability(@member, @schedule, @monday, 1)

    patch "/api/v1/playing_schedules/#{@schedule.id}",
          params: { playing_schedule: { slot_minutes: 30 } }.to_json,
          headers: @creator_headers
    assert_response :unprocessable_entity
    assert json_body["errors"].first.include?("grid settings")

    patch "/api/v1/playing_schedules/#{@schedule.id}",
          params: { playing_schedule: { description: "Bring balls" } }.to_json,
          headers: @creator_headers
    assert_response :success
  end

  test "availability rows are account-keyed only" do
    mark_availability(@member, @schedule, @monday, 1)

    assert PlayingAvailability.exists?(playing_schedule_id: @schedule.id, account_id: @member.id)
    assert_equal 0, PlayingAvailability.joins(:account)
                                       .where("playing_availabilities.account_id IS NULL").count
  end

  private

  def grid_slots(schedule, week, count)
    schedule.week_slots(schedule.normalized_week_start(week)).first(count).map do |slot|
      { slot_date: slot[:slot_date].iso8601, starts_at: slot[:starts_at].utc.iso8601 }
    end
  end

  def mark_availability(account, schedule, week, count)
    slot = schedule.week_slots(schedule.normalized_week_start(week)).first(count)
    slot.each do |s|
      PlayingAvailability.create!(playing_schedule: schedule, account: account,
                                  slot_date: s[:slot_date], starts_at: s[:starts_at], ends_at: s[:ends_at])
    end
  end
end
