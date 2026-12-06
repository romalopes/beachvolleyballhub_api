module AccountLocationPayloads
  extend ActiveSupport::Concern

  private

  def account_location_summary(account_location)
    return nil unless account_location

    {
      id: account_location.id,
      role: account_location.role,
      visibility: account_location.visibility,
      ended_at: account_location.ended_at,
      created_at: account_location.created_at,
      location: location_summary(account_location.location)
    }
  end

  def account_location_detail(account_location)
    return nil unless account_location

    account_location_summary(account_location).merge(
      updated_at: account_location.updated_at
    )
  end
end