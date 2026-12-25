require "test_helper"

# The organisation watchlist bookmark. Locks in the invariants the directory and
# the tournament "organisations I follow" filter depend on: one follow per
# account per organisation (model validation plus the composite unique index),
# and a follow that belongs to both of its sides' lifecycles without ever
# becoming a membership.
class OrganisationFollowTest < ActiveSupport::TestCase
  setup do
    @account = accounts(:one)
    @organisation = organisations(:fivb)
  end

  test "records a bookmark between an account and an organisation" do
    follow = OrganisationFollow.create!(account: @account, organisation: @organisation)

    assert follow.persisted?
    assert_equal @account, follow.account
    assert_equal @organisation, follow.organisation
  end

  test "an account follows an organisation only once" do
    OrganisationFollow.create!(account: @account, organisation: @organisation)

    duplicate = OrganisationFollow.new(account: @account, organisation: @organisation)

    # The model validation reports the duplicate nicely...
    assert_not duplicate.valid?
    assert duplicate.errors[:account_id].present?
    # ...and the composite unique index is the real guard that wins any race.
    assert_raises(ActiveRecord::RecordNotUnique) do
      duplicate.save!(validate: false)
    end
  end

  test "the same account may follow two organisations" do
    OrganisationFollow.create!(account: @account, organisation: @organisation)

    other = OrganisationFollow.new(account: @account, organisation: organisations(:volleyball_australia))

    assert other.valid?
  end

  test "two accounts may follow the same organisation" do
    OrganisationFollow.create!(account: @account, organisation: @organisation)

    other = OrganisationFollow.new(account: accounts(:two), organisation: @organisation)

    assert other.valid?
  end

  test "requires both an account and an organisation" do
    follow = OrganisationFollow.new

    assert_not follow.valid?
    assert follow.errors[:account_id].present?
    assert follow.errors[:organisation_id].present?
  end

  test "destroying the organisation removes its follows" do
    # A follow carries no history, so it is destroyed with its organisation
    # rather than ever blocking the delete the way memberships do.
    organisation = Organisation.create!(name: "Disbanded Watchlist Org")
    follow = OrganisationFollow.create!(account: @account, organisation: organisation)

    organisation.destroy!

    assert_not OrganisationFollow.exists?(follow.id)
  end
end