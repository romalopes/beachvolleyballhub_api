require "test_helper"

class FriendshipTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  # ----- validations ----------------------------------------------------------

  test "is pending by default" do
    friendship = Friendship.new(requester_account: @alice, recipient_account: @bruno)
    assert_equal "pending", friendship.status
    assert friendship.valid?
  end

  test "requires requester and recipient" do
    friendship = Friendship.new
    assert_not friendship.valid?
    assert_includes friendship.errors[:requester_account], "must exist"
    assert_includes friendship.errors[:recipient_account], "must exist"
  end

  test "prevents self friendship" do
    friendship = Friendship.new(requester_account: @alice, recipient_account: @alice)
    assert_not friendship.valid?
    assert_includes friendship.errors[:recipient_account], "cannot be the same as the requester"
  end

  test "status must be one of the known statuses" do
    friendship = Friendship.new(requester_account: @alice, recipient_account: @bruno, status: "wat")
    assert_not friendship.valid?
    assert_includes friendship.errors[:status], "is not included in the list"
  end

  test "prevents a second active relationship between the same pair (same direction)" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    duplicate = Friendship.new(requester_account: @alice, recipient_account: @bruno)
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:base],
                    "An active friendship or request already exists between these accounts"
  end

  test "prevents an active relationship in the opposite direction" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    reverse = Friendship.new(requester_account: @bruno, recipient_account: @alice)
    assert_not reverse.valid?
    assert_includes reverse.errors[:base],
                    "An active friendship or request already exists between these accounts"
  end

  test "allows a new request after the previous ones reached terminal statuses" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "declined",
                       responded_at: 31.days.ago)
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "cancelled",
                       responded_at: 2.days.ago)
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)

    assert_equal 3, Friendship.between(@alice, @bruno).count
  end

  test "between matches rows regardless of direction" do
    sent = Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    assert_includes Friendship.between(@bruno, @alice), sent
  end

  # ----- helpers --------------------------------------------------------------

  test "involves? is true for both participants only" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    assert friendship.involves?(@alice)
    assert friendship.involves?(@bruno)
    assert_not friendship.involves?(accounts(:three))
    assert_not friendship.involves?(nil)
  end

  test "other_account_for returns the counterpart" do
    friendship = Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    assert_equal @bruno, friendship.other_account_for(@alice)
    assert_equal @alice, friendship.other_account_for(@bruno)
  end

  # ----- request_allowed? (30-day decline cooldown) ---------------------------

  test "request_allowed? is false while a pending request exists in any direction" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    assert_not Friendship.request_allowed?(requester: @alice, recipient: @bruno)
    assert_not Friendship.request_allowed?(requester: @bruno, recipient: @alice)
  end

  test "request_allowed? is false during the 30-day cooldown after a decline" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "declined",
                       responded_at: 29.days.ago)
    # The declined requester must wait...
    assert_not Friendship.request_allowed?(requester: @alice, recipient: @bruno)
    # ...but the decliner may initiate their own request immediately.
    assert Friendship.request_allowed?(requester: @bruno, recipient: @alice)
  end

  test "request_allowed? is true again 30 days after a decline" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "declined",
                       responded_at: 30.days.ago)
    assert Friendship.request_allowed?(requester: @alice, recipient: @bruno)
  end

  test "request_allowed? is true right after a cancellation (no cooldown)" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "cancelled",
                       responded_at: Time.current)
    assert Friendship.request_allowed?(requester: @alice, recipient: @bruno)
  end

  test "request_allowed? is true after an accepted friendship was ended" do
    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "ended",
                       responded_at: Time.current, ended_at: Time.current)
    assert Friendship.request_allowed?(requester: @alice, recipient: @bruno)
    assert Friendship.request_allowed?(requester: @bruno, recipient: @alice)
  end

  # ----- database constraints -------------------------------------------------

  test "database enforces the status check constraint" do
    a, b = [@alice.id, @bruno.id].minmax
    assert_raises(ActiveRecord::StatementInvalid) do
      Friendship.connection.execute(
        "INSERT INTO friendships (requester_account_id, recipient_account_id, account_a_id, account_b_id, status, metadata, created_at, updated_at) " \
        "VALUES (#{@alice.id}, #{@bruno.id}, #{a}, #{b}, 'wat', '{}', now(), now())"
      )
    end
  end

  test "database enforces the no-self-friendship check constraint" do
    assert_raises(ActiveRecord::StatementInvalid) do
      Friendship.connection.execute(
        "INSERT INTO friendships (requester_account_id, recipient_account_id, account_a_id, account_b_id, status, metadata, created_at, updated_at) " \
        "VALUES (#{@alice.id}, #{@alice.id}, #{@alice.id}, #{@alice.id}, 'pending', '{}', now(), now())"
      )
    end
  end

  test "database enforces one active relationship per pair (same direction)" do
    a, b = [@alice.id, @bruno.id].minmax
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    assert_raises(ActiveRecord::RecordNotUnique) do
      Friendship.connection.execute(
        "INSERT INTO friendships (requester_account_id, recipient_account_id, account_a_id, account_b_id, status, metadata, created_at, updated_at) " \
        "VALUES (#{@alice.id}, #{@bruno.id}, #{a}, #{b}, 'pending', '{}', now(), now())"
      )
    end
  end

  test "database enforces one active relationship per pair (opposite direction)" do
    a, b = [@alice.id, @bruno.id].minmax
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    # Opposite direction insert must still use canonical (min, max)
    # The unique index on (account_a_id, account_b_id) catches the conflict.
    assert_raises(ActiveRecord::RecordNotUnique) do
      Friendship.connection.execute(
        "INSERT INTO friendships (requester_account_id, recipient_account_id, account_a_id, account_b_id, status, metadata, created_at, updated_at) " \
        "VALUES (#{@bruno.id}, #{@alice.id}, #{a}, #{b}, 'accepted', '{}', now(), now())"
      )
    end
  end

  test "database preserves terminal rows outside the active-pair indexes" do
    a, b = [@alice.id, @bruno.id].minmax
    Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    assert_nothing_raised do
      Friendship.connection.execute(
        "INSERT INTO friendships (requester_account_id, recipient_account_id, account_a_id, account_b_id, status, metadata, created_at, updated_at) " \
        "VALUES (#{@bruno.id}, #{@alice.id}, #{a}, #{b}, 'declined', '{}', now(), now())"
      )
    end
  end
end
