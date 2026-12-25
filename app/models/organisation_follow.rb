# A lightweight bookmark: an Account that wants an Organisation on its
# watchlist without belonging to it.
#
# Deliberately thinner than OrganisationMembership — no role, no status, no
# lifecycle beyond the row itself: unfollowing deletes the row, so a follow has
# no history to preserve. Following never grants what membership guards
# (visibility, roster authority); it only marks the organisation as followed.
# Uniqueness is guarded by the model validation and mirrored by a composite
# unique index that wins any race.
class OrganisationFollow < ApplicationRecord
  belongs_to :account
  belongs_to :organisation

  validates :account_id, presence: true
  validates :organisation_id, presence: true
  validates :account_id, uniqueness: { scope: :organisation_id }
end