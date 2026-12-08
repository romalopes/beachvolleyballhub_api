# The social graph of an Account (IDENTITY-277): friendships, follows and
# blocks, plus the reusable relationship checks shared by services, controllers
# and serializers (plan §5.5 — "avoid duplicating these rules").
#
# The Account is the social identity (confirmed product decision §3.1): profiles
# (PlayerProfile/CoachProfile) are never endpoints of a social relationship.
#
# All checks take the OTHER account and are safe with nil.
module SocialGraph
  extend ActiveSupport::Concern

  included do
    # Friendships. Rows involve this account as requester or recipient; the
    # Friendship model owns direction semantics.
    has_many :sent_friendships, class_name: "Friendship",
                                foreign_key: :requester_account_id, dependent: :destroy
    has_many :received_friendships, class_name: "Friendship",
                                    foreign_key: :recipient_account_id, dependent: :destroy

    # Follows, in both roles. `following_relationships` are rows where this
    # account is the follower; `follower_relationships` where it is followed.
    has_many :following_relationships, class_name: "AccountFollow",
                                       foreign_key: :follower_account_id, dependent: :destroy
    has_many :follower_relationships, class_name: "AccountFollow",
                                      foreign_key: :followed_account_id, dependent: :destroy
    has_many :following_accounts, through: :following_relationships, source: :followed_account
    has_many :follower_accounts, through: :follower_relationships, source: :follower_account

    # Blocks, in both roles (directional storage, mutual effects).
    has_many :blocks_sent, class_name: "AccountBlock",
                           foreign_key: :blocker_account_id, dependent: :destroy
    has_many :blocks_received, class_name: "AccountBlock",
                               foreign_key: :blocked_account_id, dependent: :destroy
  end

  # ----- friendship checks ----------------------------------------------------

  def friend_of?(other)
    Friendship.accepted.between(self, other).exists?
  end

  def active_friendship_with(other)
    Friendship.active_between(self, other).order(:created_at).first
  end

  def pending_friendship_with(other)
    Friendship.pending_between(self, other).order(:created_at).first
  end

  # ----- follow checks --------------------------------------------------------

  # This account follows `other`.
  def following?(other)
    return false if other.nil?

    following_relationships.exists?(followed_account_id: other.id)
  end

  # `other` follows this account.
  def followed_by?(other)
    return false if other.nil?

    follower_relationships.exists?(follower_account_id: other.id)
  end

  def follow_of(other)
    return nil if other.nil?

    following_relationships.find_by(followed_account_id: other.id)
  end

  # ----- silence checks -------------------------------------------------------

  # Has this account silenced `follower`'s social notifications?
  def silenced_actor?(follower)
    return false if follower.nil?

    follower_relationships.where(follower_account_id: follower.id).where.not(silenced_at: nil).exists?
  end

  # ----- block checks ---------------------------------------------------------

  # This account has blocked `other`.
  def blocked?(other)
    return false if other.nil?

    blocks_sent.exists?(blocked_account_id: other.id)
  end

  # `other` has blocked this account.
  def blocked_by?(other)
    return false if other.nil?

    blocks_received.exists?(blocker_account_id: other.id)
  end

  # The pair is blocked in either direction — the mutual effect of a block.
  def blocked_with?(other)
    blocked?(other) || blocked_by?(other)
  end

  # ----- combined permission rules (plan §5.5) --------------------------------

  # Whether this account may follow `other` right now. Following is immediate
  # and needs no approval; blocks in either direction are the only gate.
  def can_follow?(other)
    !other.nil? && other.id != id && !blocked_with?(other)
  end

  # Whether this account may send a friend request to `other` right now:
  # no block in either direction, no active relationship (any direction) and no
  # running 30-day cooldown from a previously declined request it sent.
  def can_request_friendship_with?(other)
    return false if other.nil? || other.id == id
    return false if blocked_with?(other)

    Friendship.request_allowed?(requester: self, recipient: other)
  end

  # Whether `friendship` can be accepted by this account (its recipient, still
  # pending, and no block has appeared since it was sent — see
  # Friendships::AcceptRequest which re-checks blocking under a lock).
  def can_accept_friendship?(friendship)
    friendship.present? && friendship.recipient_account_id == id &&
      friendship.pending? && !blocked_with?(friendship.requester_account)
  end
end
