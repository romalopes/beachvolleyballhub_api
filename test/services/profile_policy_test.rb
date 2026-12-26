require "test_helper"

class ProfilePolicyTest < ActiveSupport::TestCase
  test "Pundit constructors and scopes preserve profile authorization" do
    profile = player_profiles(:john_player)
    profile.update_columns(account_id: accounts(:one).id)

    assert PlayerProfilePolicy.new(users(:five), profile).show?
    assert PlayerProfilePolicy.new(users(:one), PlayerProfile).create?
    assert_not CoachProfilePolicy.new(users(:one), CoachProfile).create?
    assert_includes PlayerProfilePolicy::Scope.new(users(:five), PlayerProfile.all).resolve, profile
  end

  test "a regular Account can view and scope to linked profiles" do
    profile = player_profiles(:john_player)
    profile.update_columns(account_id: accounts(:one).id)
    actor = users(:five)
    policy = ProfilePolicy.new(actor: actor, profile: profile)

    assert policy.view?
    assert policy.update?  # account owner can now update their linked profile
    assert_includes ProfilePolicy.scope(PlayerProfile.all, actor: actor), profile
    assert accounts(:two).coach?
    assert_not accounts(:one).coach?
  end

  test "a coach can change only profiles they created" do
    coach = users(:three)
    own = PlayerProfile.new(display_name: "Coach owned")
    ProfileOwnership.stamp!(own, coach)
    own.save!
    other = player_profiles(:john_player)
    policy = ProfilePolicy.new(actor: coach, profile: other)

    assert policy.view? # shared content remains visible to training managers
    assert_not policy.update?
    assert_not policy.invite?
    assert_not policy.review_claim?
    assert ProfilePolicy.new(actor: coach, profile: own).invite?
    assert ProfilePolicy.new(actor: coach, profile: own).review_claim?
    assert_not policy.destroy?
    assert ProfilePolicy.new(actor: coach, profile: own).update?
    assert ProfilePolicy.new(actor: coach, profile: own).destroy?
  end

  test "private profiles remain hidden from unrelated coaches" do
    private_profile = PlayerProfile.create!(
      display_name: "Policy Private",
      visibility: "private",
      created_by: users(:three),
      created_by_account: accounts(:three)
    )

    policy = ProfilePolicy.new(actor: users(:six), profile: private_profile)
    assert_not policy.view?
    assert_not policy.update?
    assert_not policy.invite?
  end

  test "administrators and curators retain their established oversight actions" do
    profile = player_profiles(:john_player)
    admin = ProfilePolicy.new(actor: users(:two), profile: profile)
    curator = ProfilePolicy.new(actor: users(:four), profile: profile)

    assert admin.view?
    assert admin.update?
    assert admin.invite?
    assert admin.review_claim?
    assert admin.merge?
    assert admin.destroy?
    assert curator.view?
    assert curator.update?
    assert curator.invite?
    assert curator.merge?
    assert curator.destroy?
  end

  test "both profile kinds allow their creator without requiring a coach role" do
    [ PlayerProfile, CoachProfile ].each do |klass|
      own = klass.new(display_name: "Creator profile", visibility: "private")
      ProfileOwnership.stamp!(own, users(:one))
      own.save!
      creator = ProfilePolicy.new(actor: users(:one), profile: own)
      assert creator.view?
      assert creator.update?
      assert creator.destroy?
      unrelated = ProfilePolicy.new(actor: users(:three), profile: own)
      assert_not unrelated.update?
      assert_not unrelated.destroy?
    end
  end

  test "creators and curators can delete unused profiles of either kind" do
    [ PlayerProfile, CoachProfile ].each do |klass|
      [ users(:one), users(:four) ].each do |actor|
        profile = klass.new(display_name: "Unused profile")
        ProfileOwnership.stamp!(profile, users(:one))
        profile.save!
        ProfileDeletionBlocker.destroy!(profile: profile, user: actor)
        assert_not klass.exists?(profile.id)
      end
    end
  end

  test "assessment history still blocks deletion for every permitted actor" do
    [ player_profiles(:pedro_player), coach_profiles(:maria_coach) ].each do |profile|
      profile.update_columns(created_by_id: users(:one).id, created_by_account_id: accounts(:one).id)
      [ users(:one), users(:four), users(:two) ].each do |actor|
        error = assert_raises(ProfileDeletionBlocker::Blocked) do
          ProfileDeletionBlocker.destroy!(profile: profile, user: actor)
        end
        assert_includes error.references, "assessments"
        assert profile.class.exists?(profile.id)
      end
    end
  end

  # Drafts are nobody's history yet: they neither block the hard delete nor
  # survive it. This is the row shape that used to leak out of a deleted
  # assessment session — definition-based, scored, restrictive children — and
  # then blocked the profile forever.
  test "a draft assessment is work in progress: it neither blocks deletion nor survives it" do
    profile = PlayerProfile.new(display_name: "Draft only")
    ProfileOwnership.stamp!(profile, users(:one))
    profile.save!

    definition = assessment_definitions(:balanced)
    draft = Assessment.new(
      player_profile: profile,
      coach_profile: coach_profiles(:maria_coach),
      assessment_definition: definition,
      status: "draft"
    )
    definition.assessment_categories.ordered.each do |discipline|
      draft.assessment_category_scores.build(
        assessment_category: discipline,
        scale: "one_to_ten",
        reported_value: 8,
        score: 80
      )
    end
    draft.save!

    assert_not_includes ProfileDeletionBlocker.blockers(profile), "assessments"

    ProfileDeletionBlocker.destroy!(profile: profile, user: users(:one))

    assert_not PlayerProfile.exists?(profile.id)
    assert_not Assessment.exists?(draft.id)
    assert_empty AssessmentCategoryScore.where(assessment_id: draft.id)
  end

  # Published club knowledge and retractions remain protected history; only the
  # draft rows became discardable.
  test "published and retracted assessments still block deletion" do
    profile = PlayerProfile.new(display_name: "Rated history")
    ProfileOwnership.stamp!(profile, users(:one))
    profile.save!
    active = Assessment.create!(
      player_profile: profile, coach_profile: coach_profiles(:maria_coach),
      created_by: users(:six), custom_discipline: "Blocking", score: 30,
      reported_value: 3, scale: "one_to_ten", status: "active"
    )
    withdrawn = Assessment.create!(
      player_profile: profile, coach_profile: coach_profiles(:maria_coach),
      created_by: users(:six), custom_discipline: "Blocking", score: 30,
      reported_value: 3, scale: "one_to_ten", status: "withdrawn"
    )

    assert_includes ProfileDeletionBlocker.blockers(profile), "assessments"
    error = assert_raises(ProfileDeletionBlocker::Blocked) do
      ProfileDeletionBlocker.destroy!(profile: profile, user: users(:one))
    end
    assert_includes error.references, "assessments"
    assert PlayerProfile.exists?(profile.id)
    assert Assessment.exists?(active.id)
    assert Assessment.exists?(withdrawn.id)
  end

  test "profile creation permissions distinguish player and coach profiles" do
    player = ProfilePolicy.new(actor: users(:one))
    coach = ProfilePolicy.new(actor: users(:three))
    curator = ProfilePolicy.new(actor: users(:four))
    unprivileged = ProfilePolicy.new(actor: users(:five))

    assert player.create_player?
    assert_not player.create_coach?
    assert coach.create_player?
    assert coach.create_coach?
    assert curator.create_player?
    assert curator.create_coach?
    assert_not unprivileged.create_player?
    assert_not unprivileged.create_coach?
  end
end
