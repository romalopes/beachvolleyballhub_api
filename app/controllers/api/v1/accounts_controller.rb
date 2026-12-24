module Api
  module V1
    class AccountsController < ApplicationController
      before_action :require_authentication

      def show
        target = requested_account_id ? viewable_account! : current_account
        return if performed?

        render json: account_payload(target, include_contact: can_manage_account?(target), include_user: Current.user.admin?)
      end

      # Roster management searches recorded Accounts, including Accounts that
      # have not yet been claimed by a login User.
      def search
        return render json: { error: "Forbidden" }, status: :forbidden unless Current.user.content_manager?

        term = params[:q].to_s.strip
        return render json: [] if term.length < 2

        pattern = "%#{ActiveRecord::Base.sanitize_sql_like(term)}%"
        accounts = Account.joins(:contact_detail)
                          .where("contact_details.first_name ILIKE :q OR contact_details.last_name ILIKE :q OR CONCAT_WS(' ', contact_details.first_name, contact_details.last_name) ILIKE :q", q: pattern)
                          .order("contact_details.last_name", "contact_details.first_name", :id)
                          .limit(25)
        render json: accounts.map { |account| { id: account.id, full_name: account.full_name, account_status: account.claimed? ? "connected" : "unclaimed" } }
      end

      def update
        account = requested_account_id ? editable_account! : current_account
        return if performed?

        account.build_account_address unless account.account_address

        if account.update(account_params)
          render json: account_payload(account, include_contact: true)
        else
          render json: { errors: account.errors.full_messages }, status: :unprocessable_entity
        end
      rescue ActiveRecord::RecordNotUnique
        render json: { errors: [ "An account already exists for this user." ] }, status: :unprocessable_entity
      end

      def update_password
        user = Current.user
        unless user.authenticate(params[:current_password])
          return render json: { errors: [ "Current password is incorrect." ] }, status: :unprocessable_entity
        end

        if params[:password].blank? || params[:password].length < 8
          return render json: { errors: [ "Password must be at least 8 characters." ] }, status: :unprocessable_entity
        end

        if params[:password] != params[:password_confirmation]
          return render json: { errors: [ "Password confirmation does not match." ] }, status: :unprocessable_entity
        end

        if user.update(password: params[:password], password_confirmation: params[:password_confirmation])
          user.sessions.where.not(id: Current.session.id).destroy_all
          render json: { message: "Password changed successfully." }
        else
          render json: { errors: user.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # GET /api/v1/accounts/member_search
      # Public member discovery. With a search term (>= 2 chars) it performs a
      # name/username search; with a blank term it returns a paginated, randomly
      # ordered page of eligible accounts so the Discover People page is never
      # empty. Returns eligible accounts with public profiles only.
      #
      # When `friend_only=true` and the user is authenticated, only returns
      # accounts that have an accepted friendship with the current user.
      # Used by the messaging feature to find friends to message.
      def member_search
        return render json: { data: [], meta: { page: 1, per_page: 20, total: 0, total_pages: 0 } } unless AppSetting.public_profiles_enabled?

        term = params[:q].to_s.strip
        # A single character is too ambiguous to search; show the discovery list
        # instead (same result as a blank query for the /people page).
        discovery_mode = term.length < 2

        # Build base scope: accounts with public profiles, excluding unclaimed/staff roster accounts
        base_scope = discoverable_accounts_scope

        # Apply friendship filter if requested and user is authenticated
        friend_only = ActiveModel::Type::Boolean.new.cast(params[:friend_only])
        if friend_only && current_account
          # Resolve the current user's accepted friends in both directions and
          # keep only those accounts. Two simple indexed queries beat a CASE
          # subquery here: no bind-parameter edge cases, no raw SQL fragments.
          sent_friend_ids = Friendship.where(requester_account_id: current_account.id, status: "accepted").pluck(:recipient_account_id)
          received_friend_ids = Friendship.where(recipient_account_id: current_account.id, status: "accepted").pluck(:requester_account_id)
          friend_account_ids = (sent_friend_ids + received_friend_ids).uniq

          base_scope = base_scope.where(id: friend_account_ids)
        end

        # Apply search filter (discovery mode shows all eligible accounts)
        search_scope = base_scope
        unless discovery_mode
          pattern = "%#{ActiveRecord::Base.sanitize_sql_like(term)}%"
          search_scope = base_scope.where(
            "accounts.slug ILIKE :q OR account_profiles.display_name ILIKE :q OR contact_details.first_name ILIKE :q OR contact_details.last_name ILIKE :q OR CONCAT_WS(' ', contact_details.first_name, contact_details.last_name) ILIKE :q",
            q: pattern
          )
        end

        # Apply role filter if provided
        search_scope = apply_role_filter(search_scope, params[:role])

        # Paginate
        total = search_scope.count
        per_page = params[:per_page].to_i
        per_page = 20 if per_page < 1
        per_page = 50 if per_page > 50 # Cap at 50 for discovery
        page = params[:page].to_i
        page = 1 if page < 1
        offset = (page - 1) * per_page

        ordered_scope = if discovery_mode
          # Random but stable page ordering so pagination doesn't reshuffle rows
          # between pages: order by a deterministic randomized sort key.
          search_scope.order(Arel.sql("MD5(accounts.id::text || '#{discovery_seed}')"))
        else
          search_scope.order("account_profiles.display_name", "accounts.id")
        end

        accounts = ordered_scope.limit(per_page)
                               .offset(offset)

        render json: {
          data: accounts.map { |account| member_search_account_payload(account) },
          meta: {
            page: page,
            per_page: per_page,
            total: total,
            total_pages: total.zero? ? 0 : (total.to_f / per_page).ceil
          }
        }
      end

      # GET /api/v1/accounts/suggestions
      # Friends-of-friends recommendations for the current account.
      #
      # When the viewer has no friends-of-friends to suggest (e.g. a new account
      # with zero friends), falls back to a randomized page of discoverable
      # public accounts so the "People You May Know" section is never empty.
      # The viewer's own account, existing friends, pending requests, blocked
      # accounts and declined-within-cooldown accounts are always excluded.
      def suggestions
        return render json: { data: [], meta: { page: 1, per_page: 5, total: 0, total_pages: 0 } } unless AppSetting.public_profiles_enabled?

        per_page = params[:per_page].to_i
        per_page = 5 if per_page < 1
        per_page = 20 if per_page > 20
        page = params[:page].to_i
        page = 1 if page < 1

        # An authenticated user without an Account has no social graph to
        # personalize from; serve the randomized discovery fallback directly.
        viewer = Current.user.account
        if viewer.nil?
          fallback_scope = apply_role_filter(discoverable_accounts_scope, params[:role])
          total = fallback_scope.count
          accounts = fallback_scope.order(Arel.sql("MD5(accounts.id::text || '#{discovery_seed}')"))
                                   .limit(per_page).offset((page - 1) * per_page)
          return render json: {
            data: accounts.map { |account| member_search_account_payload(account).merge(mutual_friends_count: 0, relationship_state: nil) },
            meta: { page: page, per_page: per_page, total: total, total_pages: total.zero? ? 0 : (total.to_f / per_page).ceil, fallback: true }
          }
        end

        # Get friends-of-friends using the SocialGraph concern
        friend_ids = (viewer.sent_friendships.accepted | viewer.received_friendships.accepted).pluck(:requester_account_id, :recipient_account_id).flatten.uniq - [viewer.id]

        # Exclude: current friends, pending requests (either direction), blocked accounts, declined with cooldown, self
        excluded_ids = friend_ids + [viewer.id]

        # Add pending sent requests
        excluded_ids += viewer.sent_friendships.pending.pluck(:recipient_account_id)
        # Add pending received requests
        excluded_ids += viewer.received_friendships.pending.pluck(:requester_account_id)
        # Add blocked in either direction
        excluded_ids += viewer.blocks_sent.pluck(:blocked_account_id)
        excluded_ids += viewer.blocks_received.pluck(:blocker_account_id)
        # Add decline cooldown accounts
        excluded_ids += Friendship.where(requester_account_id: viewer.id, status: "declined")
                                  .where("responded_at > ?", Friendship::DECLINE_COOLDOWN.ago)
                                  .pluck(:recipient_account_id)

        excluded_ids = excluded_ids.compact.uniq

        # Find friends of friends: accounts connected by an accepted friendship
        # to any of the viewer's friends (either direction).
        fof_scope =
          if friend_ids.empty?
            Account.none
          else
            Account.joins(<<~SQL.squish)
              INNER JOIN friendships ON
                (friendships.requester_account_id = accounts.id AND friendships.recipient_account_id IN (#{friend_ids.map(&:to_i).join(",")})) OR
                (friendships.recipient_account_id = accounts.id AND friendships.requester_account_id IN (#{friend_ids.map(&:to_i).join(",")}))
            SQL
                   .where(friendships: { status: "accepted" })
                   .where.not(id: excluded_ids)
                   .where(account_profile: { profile_visibility: "public" })
                   .where.not(user_id: nil)
                   .includes(:account_profile, :player_profiles, :coach_profiles)
                   .distinct
          end

        # Apply role filter if provided
        fof_scope = apply_role_filter(fof_scope, params[:role])

        # Calculate mutual friends count for each candidate
        total = fof_scope.count
        fallback = false

        candidate_scope =
          if total.zero? && page == 1
            # No friends-of-friends: fall back to randomized discoverable accounts.
            fallback = true
            fallback_scope = discoverable_accounts_scope.where.not(id: excluded_ids)
            fallback_scope = apply_role_filter(fallback_scope, params[:role])
            total = fallback_scope.count
            fallback_scope.order(Arel.sql("MD5(accounts.id::text || '#{discovery_seed}')"))
          else
            fof_scope.order("account_profiles.display_name", "accounts.id")
          end

        accounts = candidate_scope.limit(per_page).offset((page - 1) * per_page)

        # Build response with mutual friends count
        data = accounts.map do |account|
          mutual_count = calculate_mutual_friends(viewer, account)
          payload = member_search_account_payload(account)
          payload[:mutual_friends_count] = mutual_count
          payload[:relationship_state] = viewer_relationship_state(viewer, account)
          payload
        end

        render json: {
          data: data,
          meta: {
            page: page,
            per_page: per_page,
            total: total,
            total_pages: total.zero? ? 0 : (total.to_f / per_page).ceil,
            fallback: fallback
          }
        }
      end

      private

      def current_account
        Current.user.account || Current.user.build_account
      end

      def editable_account!
        target = Account.find(requested_account_id)
        return target if can_manage_account?(target)

        render json: { error: "Forbidden" }, status: :forbidden
        nil
      end

      def viewable_account!
        target = Account.find(requested_account_id)
        return target if can_view_account?(target)

        render json: { error: "Forbidden" }, status: :forbidden
        nil
      end

      def can_view_account?(target)
        can_manage_account?(target) || Current.user.coach?
      end

      def can_manage_account?(target)
        return false unless target
        return true if Current.user.account&.id == target.id

        Current.user.admin? || Current.user.curator?
      end

      def requested_account_id
        params[:account_id].presence || params[:id].presence
      end

      def account_payload(account, include_contact:, include_user: false)
        address = account.account_address
        payload = {
          id: account.id,
          slug: account.slug,
          first_name: include_contact ? account.first_name : nil,
          last_name: include_contact ? account.last_name : nil,
          full_name: account.full_name.presence || "Account ##{account.id}",
          email: include_contact ? account.email : nil,
          phone: include_contact ? account.phone : nil,
          date_of_birth: include_contact ? account.date_of_birth : nil,
          can_edit: can_manage_account?(account),
          address: {
            street_address: include_contact ? address&.street_address : nil,
            city: include_contact ? address&.city : nil,
            state: include_contact ? address&.state : nil,
            postal_code: include_contact ? address&.postal_code : nil,
            country: include_contact ? address&.country : nil
          },
          player_profiles: account.player_profiles.active.order(:id).map { |profile|
            {
              id: profile.id,
              name: profile.full_name.presence || profile.display_name || "Player profile ##{profile.id}",
              display_name: profile.display_name,
              self_reported_level: profile.self_reported_level,
              preferred_function: profile.preferred_function,
              official_skill_level: profile.official_skill_level,
              official_skill_level_score: profile.official_skill_level_score,
              official_skill_level_source_type: profile.official_skill_level_source_type,
              official_skill_level_source_id: profile.official_skill_level_source_id,
              official_skill_level_calculated_at: profile.official_skill_level_calculated_at
            }
          },
          coach_profiles: account.coach_profiles.active.order(:id).map { |profile|
            { id: profile.id, name: profile.full_name.presence || profile.display_name || "Coach profile ##{profile.id}" }
          },
          organisation_memberships: organisation_membership_payloads(account),
          group_memberships: group_membership_payloads(account)
        }
        payload[:user] = account_user_payload(account.user) if include_user && account.persisted?
        payload
      end

      def account_user_payload(user)
        return nil unless user

        account = user.account
        {
          id: user.id,
          name: user.name,
          email_address: user.email_address,
          first_name: account&.first_name,
          last_name: account&.last_name,
          account_id: account&.id,
          roles: user.roles.map { |role| { id: role.id, name: role.name } }
        }
      end

      def organisation_membership_payloads(account)
        account.organisation_memberships.includes(:organisation).order(:id).map do |membership|
          {
            id: membership.id,
            account_id: membership.account_id,
            organisation_id: membership.organisation_id,
            role: membership.role,
            status: membership.status,
            joined_at: membership.joined_at,
            left_at: membership.left_at,
            organisation: {
              id: membership.organisation.id,
              name: membership.organisation.name,
              slug: membership.organisation.slug,
              status: membership.organisation.status
            }
          }
        end
      end

      def group_membership_payloads(account)
        account.group_memberships.includes(group: :organisation).order(:id).map do |membership|
          group = membership.group
          {
            id: membership.id,
            account_id: membership.account_id,
            group_id: membership.group_id,
            role: membership.role,
            status: membership.status,
            joined_at: membership.joined_at,
            left_at: membership.left_at,
            group: {
              id: group.id,
              name: group.name,
              status: group.status,
              organisation: group.organisation && {
                id: group.organisation.id,
                name: group.organisation.name,
                slug: group.organisation.slug
              }
            }
          }
        end
      end

      # Base scope for public member discovery: accounts with a public profile
      # and a contact detail, excluding unclaimed/staff roster accounts.
      def discoverable_accounts_scope
        Account.joins("INNER JOIN account_profiles ON account_profiles.account_id = accounts.id INNER JOIN contact_details ON contact_details.account_id = accounts.id")
               .where("account_profiles.profile_visibility = ?", "public")
               .where.not(user_id: nil) # Exclude unclaimed roster accounts
               .includes(:account_profile, :player_profiles, :coach_profiles)
      end

      # Narrows a discoverable scope by role ("player"/"coach"). Unknown or
      # blank roles leave the scope unchanged.
      def apply_role_filter(scope, role)
        return scope unless role.present? && %w[player coach all].include?(role)

        case role
        when "player" then scope.where(id: PlayerProfile.active.select(:account_id))
        when "coach" then scope.where(id: CoachProfile.active.select(:account_id))
        else scope
        end
      end

      # Seed for deterministic "randomized" discovery ordering. Deriving it
      # from the current date keeps the order stable across every request in a
      # day (so pagination across pages does not overlap or skip accounts)
      # while still rotating the order each day for a discovery feel.
      def discovery_seed
        @discovery_seed ||= Date.current.iso8601
      end

      def member_search_account_payload(account)
        profile = account.account_profile
        viewer = Current.user&.account
        {
          id: account.id,
          slug: account.slug,
          display_name: profile&.display_name.presence || account.full_name,
          avatar_url: profile&.avatar&.attached? ? profile.profile_image_endpoint(:avatar, viewer) : nil,
          roles: account_roles(account),
          location: account_public_location(account)
        }
      end

      def account_roles(account)
        roles = []
        roles << "player" if account.player_profiles.active.exists?
        roles << "coach" if account.coach_profiles.active.exists?
        roles << "admin" if account.admin?
        roles << "curator" if account.curator?
        roles
      end

      def account_public_location(account)
        return nil unless account

        account_location = account.account_locations.publicly_visible.includes(:location).ordered.first
        return nil unless account_location

        location = account_location.location
        {
          id: account_location.id,
          role: account_location.role,
          visibility: "public",
          location: {
            id: location.id,
            name: location.name,
            slug: location.slug,
            location_type: location.location_type,
            locality: location.locality,
            administrative_area: location.administrative_area,
            country_code: location.country_code
          }
        }
      end

      def calculate_mutual_friends(viewer, target)
        # Count distinct mutual friends (accepted friendships)
        viewer_friend_ids = viewer.sent_friendships.accepted.pluck(:requester_account_id, :recipient_account_id).flatten.uniq - [viewer.id]
        target_friend_ids = target.sent_friendships.accepted.pluck(:requester_account_id, :recipient_account_id).flatten.uniq - [target.id]
        (viewer_friend_ids & target_friend_ids).count
      end

      def viewer_relationship_state(viewer, target)
        friendship = Friendship.active_between(viewer, target).first
        {
          is_friend: viewer.friend_of?(target),
          friendship_status: friendship&.status,
          pending_friendship: friendship&.pending? ? {
            id: friendship.id,
            direction: (friendship.requester_account_id == viewer.id ? "sent" : "received")
          } : nil,
          is_following: viewer.following?(target),
          is_followed_by: viewer.followed_by?(target),
          is_blocked: viewer.blocked?(target),
          has_blocked_viewer: viewer.blocked_by?(target),
          can_send_friend_request: viewer.can_request_friendship_with?(target)
        }
      end

      def account_params
        permitted = params.permit(
          :first_name, :last_name, :email, :phone, :date_of_birth,
          address: %i[street_address city state postal_code country]
        )
        permitted = permitted.to_h
        if (address = permitted.delete("address") || permitted.delete(:address))
          permitted[:account_address_attributes] = address unless address.values.all?(&:blank?)
        end
        permitted
      end
    end
  end
end
