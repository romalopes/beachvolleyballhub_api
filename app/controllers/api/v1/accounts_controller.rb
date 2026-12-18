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
      # Public member search for people discovery.
      # Returns eligible accounts with public profiles only.
      def member_search
        return render json: { data: [], meta: { page: 1, per_page: 20, total: 0, total_pages: 0 } } unless AppSetting.public_profiles_enabled?

        term = params[:q].to_s.strip
        return render json: { data: [], meta: { page: 1, per_page: 20, total: 0, total_pages: 0 } } if term.length < 2

        # Build base scope: accounts with public profiles, excluding unclaimed/staff roster accounts
        base_scope = Account.joins("INNER JOIN account_profiles ON account_profiles.account_id = accounts.id INNER JOIN contact_details ON contact_details.account_id = accounts.id")
                           .where("account_profiles.profile_visibility = ?", "public")
                           .where.not(user_id: nil) # Exclude unclaimed roster accounts
                           .includes(:account_profile, :player_profiles, :coach_profiles)

        # Apply search filter
        pattern = "%#{ActiveRecord::Base.sanitize_sql_like(term)}%"
        search_scope = base_scope.where(
          "accounts.slug ILIKE :q OR account_profiles.display_name ILIKE :q OR contact_details.first_name ILIKE :q OR contact_details.last_name ILIKE :q OR CONCAT_WS(' ', contact_details.first_name, contact_details.last_name) ILIKE :q",
          q: pattern
        )

        # Apply role filter if provided
        if params[:role].present? && %w[player coach all].include?(params[:role])
          case params[:role]
          when "player"
            search_scope = search_scope.where(id: PlayerProfile.active.select(:account_id))
          when "coach"
            search_scope = search_scope.where(id: CoachProfile.active.select(:account_id))
          end
        end

        # Paginate
        total = search_scope.count
        per_page = params[:per_page].to_i
        per_page = 20 if per_page < 1
        per_page = 50 if per_page > 50 # Cap at 50 for discovery
        page = params[:page].to_i
        page = 1 if page < 1
        offset = (page - 1) * per_page

        accounts = search_scope.order("account_profiles.display_name", "accounts.id")
                               .limit(per_page)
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
      def suggestions
        return render json: { data: [], meta: { page: 1, per_page: 5, total: 0, total_pages: 0 } }

        viewer = Current.user.account
        per_page = params[:per_page].to_i
        per_page = 5 if per_page < 1
        per_page = 20 if per_page > 20
        page = params[:page].to_i
        page = 1 if page < 1

        # Get friends-of-friends using the SocialGraph concern
        friend_ids = (viewer.sent_friendships.accepted | viewer.received_friendships.accepted). pluck(:requester_account_id, :recipient_account_id).flatten.uniq - [viewer.id]
        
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

        # Find friends of friends
        fof_scope = Account.joins(:friendships)
                          .where(friendships: { requester_account_id: friend_ids })
                          .or(Account.joins(:friendships).where(friendships: { recipient_account_id: friend_ids }))
                          .where(friendships: { status: "accepted" })
                          .where.not(id: excluded_ids)
                          .where(account_profile: { profile_visibility: "public" })
                          .where.not(user_id: nil)
                          .includes(:account_profile, :player_profiles, :coach_profiles)
                          .distinct

        # Apply role filter if provided
        if params[:role].present? && %w[player coach all].include?(params[:role])
          case params[:role]
          when "player"
            fof_scope = fof_scope.where(id: PlayerProfile.active.select(:account_id))
          when "coach"
            fof_scope = fof_scope.where(id: CoachProfile.active.select(:account_id))
          end
        end

        # Calculate mutual friends count for each candidate
        total = fof_scope.count
        accounts = fof_scope.limit(per_page).offset((page - 1) * per_page)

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
            total_pages: total.zero? ? 0 : (total.to_f / per_page).ceil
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
