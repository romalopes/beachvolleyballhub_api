module AccountLocations
  # Transactionally replaces an active AccountLocation for a given account and role.
  # If an active assignment exists, it is ended (ended_at set) and a new one is created.
  # Visibility-only updates are handled by the caller updating the existing record in place.
  class Replacer
    MAX_RETRIES = 2

    # @param account [Account] the owning account (must be persisted)
    # @param location [Location] the canonical Location to assign
    # @param role [String] one of "origin", "base", "current"
    # @param visibility [String] one of "public", "friends", "private"
    # @return [AccountLocation] the newly created active assignment
    def self.call(account:, location:, role:, visibility: "private")
      new(account:, location:, role:, visibility:).call
    end

    def initialize(account:, location:, role:, visibility:)
      @account = account
      @location = location
      @role = role
      @visibility = visibility
    end

    def call
      retries = 0
      loop do
        begin
          return create_replacement
        rescue ActiveRecord::RecordNotUnique => e
          raise e unless unique_violation_on_active_index?(e) && retries < MAX_RETRIES

          retries += 1
          # Another concurrent request created a row; reload and retry
          next
        end
      end
    end

    private

    attr_reader :account, :location, :role, :visibility

    def create_replacement
      AccountLocation.transaction do
        # End any currently active assignment for this account and role
        existing = account.account_locations.active.by_role(role).lock(true).first
        if existing
          existing.update!(ended_at: Time.current)
        end

        # Create the new active assignment
        account.account_locations.create!(
          location: location,
          role: role,
          visibility: visibility,
          ended_at: nil
        )
      end
    end

    def unique_violation_on_active_index?(error)
      error.message.include?("index_account_locations_active_per_role")
    end
  end
end