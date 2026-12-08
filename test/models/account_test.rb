require "test_helper"

class AccountTest < ActiveSupport::TestCase
  test "is valid and reads private details from ContactDetail" do
    account = accounts(:one)
    assert account.valid?
    assert_equal "John Smith", account.full_name
    assert_equal "one@example.com", account.email
  end

  test "every account automatically gets one ContactDetail on creation" do
    user = User.create!(email_address: "curator-four@example.com", password: "password123")
    account = Account.create!(user: user)

    assert account.contact_detail.persisted?
    assert_equal "curator-four", account.contact_detail.first_name
    assert_nil account.contact_detail.last_name
    assert_equal "curator-four@example.com", account.contact_detail.email
    assert_equal 1, ContactDetail.where(account_id: account.id).count
  end

  test "account can own multiple player and coach profiles without a Person association" do
    account = accounts(:one)
    another_player = account.player_profiles.create!(display_name: "John second record", status: "active", visibility: "shared")
    coach = account.coach_profiles.create!(display_name: "John coach record", status: "active", visibility: "shared")

    assert_includes account.player_profiles.reload, another_player
    assert_includes account.coach_profiles.reload, coach
    assert_not_respond_to account, :person
  end

  test "an account without profiles is valid" do
    account = create_account!(first_name: "Profileless", last_name: "Account")

    assert_empty account.player_profiles
    assert_empty account.coach_profiles
    assert account.contact_detail.persisted?
  end

  test "contact fields update ContactDetail and stay separate from login credentials" do
    account = accounts(:one)
    login_email = account.user.email_address

    account.update!(first_name: "Carlos", last_name: "Santos", phone: "+61409999999", email: "private@example.net")

    assert_equal "Carlos Santos", account.reload.full_name
    assert_equal "+61409999999", account.contact_detail.reload.phone
    assert_equal "private@example.net", account.contact_detail.email
    assert_equal login_email, account.user.reload.email_address
  end

  test "Account has no Person foreign key or association" do
    assert_not_respond_to accounts(:one), :person
    assert_not Account.column_names.include?("person_id")
    assert_not_respond_to users(:one), :person
  end

  test "user_id remains unique" do
    duplicate = Account.new(user: accounts(:one).user)
    assert_not duplicate.valid?
  end

  test "destroying an account removes its private details and leaves roster identity untouched" do
    account = create_account!(first_name: "Disposable", last_name: "Account")
    detail_id = account.contact_detail.id

    assert account.destroy
    assert_not ContactDetail.exists?(detail_id)
  end
end

# SocialGraph (IDENTITY-277) tests for Account
class AccountSocialGraphTest < ActiveSupport::TestCase
  setup do
    @alice = accounts(:one)
    @bruno = accounts(:two)
  end

  test "friend_of? is only true for an accepted friendship" do
    assert_not @alice.friend_of?(@bruno)

    pending_request = Friendship.create!(requester_account: @alice, recipient_account: @bruno)
    assert_not @alice.friend_of?(@bruno), "pending requests are not friendships"

    pending_request.update!(status: "accepted", responded_at: Time.current)
    assert @alice.friend_of?(@bruno)
    assert @bruno.friend_of?(@alice), "friendship is mutual"
  end

  test "following? and followed_by? are directional" do
    assert_not @alice.following?(@bruno)
    assert_not @bruno.followed_by?(@alice)

    AccountFollow.create!(follower_account: @alice, followed_account: @bruno)
    assert @alice.following?(@bruno)
    assert @bruno.followed_by?(@alice)
    assert_not @bruno.following?(@alice), "following is one-way"
  end

  test "blocked_with? reports the pair as blocked in either direction" do
    assert_not @alice.blocked_with?(@bruno)

    AccountBlock.create!(blocker_account: @alice, blocked_account: @bruno)
    assert @alice.blocked?(@bruno)
    assert @bruno.blocked_by?(@alice)
    assert @alice.blocked_with?(@bruno)
    assert @bruno.blocked_with?(@alice)
  end

  test "silenced_actor? detects a silenced follower" do
    follow = AccountFollow.create!(follower_account: @bruno, followed_account: @alice)
    assert_not @alice.silenced_actor?(@bruno)

    follow.silence!
    assert @alice.silenced_actor?(@bruno)
  end

  test "can_follow? is false for self and blocked pairs" do
    assert_not @alice.can_follow?(@alice)
    assert @alice.can_follow?(@bruno)

    AccountBlock.create!(blocker_account: @bruno, blocked_account: @alice)
    assert_not @alice.can_follow?(@bruno), "cannot follow someone who blocked you"
    assert_not @bruno.can_follow?(@alice), "cannot follow someone you blocked"
  end

  test "can_request_friendship_with? respects blocks, active rows and the decline cooldown" do
    assert @alice.can_request_friendship_with?(@bruno)
    assert_not @alice.can_request_friendship_with?(@alice), "no self request"

    Friendship.create!(requester_account: @alice, recipient_account: @bruno, status: "declined",
                       responded_at: 5.days.ago)
    assert_not @alice.can_request_friendship_with?(@bruno), "cooldown running"

    AccountBlock.create!(blocker_account: @alice, blocked_account: @bruno)
    assert_not @bruno.can_request_friendship_with?(@alice), "blocked pair"
  end
end
