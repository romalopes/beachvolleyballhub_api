module Api
  module V1
    class AccountLocationsController < ApplicationController
      include AccountLocationPayloads
      include LocationPayloads

      before_action :require_authentication
      before_action :set_account

      # GET /api/v1/account/locations
      def index
        if params[:visibility] == "public" && !request.headers["Authorization"].present?
          # Public anonymous request: return only public assignments for the
          # signed-in account if a session token is present, otherwise empty.
          # (Full public catalogue without auth is out of scope for MVP.)
          if Current.user&.account
            assignments = @account.account_locations.publicly_visible.includes(:location).ordered
          else
            assignments = []
          end
          response.headers["Cache-Control"] = "public, max-age: 300"
          response.headers["Vary"] = "Authorization"
        else
          assignments = @account.account_locations.includes(:location).ordered
          response.headers["Cache-Control"] = "private, no-store"
          response.headers["Vary"] = "Authorization"
        end

        render json: {
          account_locations: assignments.map { |al| account_location_summary(al) }
        }
      end

      # POST /api/v1/account/locations
      def create
        location = Location.find_by(id: account_location_params[:location_id])
        unless location
          return render json: { errors: ["Location not found"] }, status: :not_found
        end

        unless location.usable_by?(@account)
          return render json: { errors: ["Location is not selectable"] }, status: :unprocessable_entity
        end

        result = AccountLocations::Replacer.call(
          account: @account,
          location: location,
          role: account_location_params[:role],
          visibility: account_location_params[:visibility] || "private"
        )

        response.headers["Cache-Control"] = "private, no-store"
        response.headers["Vary"] = "Authorization"
        render json: { account_location: account_location_detail(result) }, status: :created
      rescue AccountLocations::Replacer::ReplacementFailed => e
        render json: { errors: [e.message] }, status: :unprocessable_entity
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      rescue ActiveRecord::RecordNotUnique
        # Retry once on race condition
        retry_once && return
        render json: { errors: ["Could not save assignment, please try again"] }, status: :conflict
      end

      # PATCH /api/v1/account/locations/:id
      def update
        account_location = @account.account_locations.find(params[:id])

        if account_location_params.key?(:location_id)
          # Location change → replace via Replacer
          location = Location.find_by(id: account_location_params[:location_id])
          unless location
            return render json: { errors: ["Location not found"] }, status: :not_found
          end
          unless location.usable_by?(@account)
            return render json: { errors: ["Location is not selectable"] }, status: :unprocessable_entity
          end

          result = AccountLocations::Replacer.call(
            account: @account,
            location: location,
            role: account_location.role,
            visibility: account_location_params[:visibility] || account_location.visibility
          )
          response.headers["Cache-Control"] = "private, no-store"
          response.headers["Vary"] = "Authorization"
          render json: { account_location: account_location_detail(result) }
        else
          # Visibility-only update in place
          account_location.assign_attributes(account_location_params.except(:location_id, :role))
          if account_location.save
            response.headers["Cache-Control"] = "private, no-store"
            response.headers["Vary"] = "Authorization"
            render json: { account_location: account_location_detail(account_location) }
          else
            render json: { errors: account_location.errors.full_messages }, status: :unprocessable_entity
          end
        end
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Assignment not found" }, status: :not_found
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # DELETE /api/v1/account/locations/:id
      def destroy
        account_location = @account.account_locations.active.find(params[:id])
        account_location.update!(ended_at: Time.current)
        head :no_content
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Assignment not found" }, status: :not_found
      end

      private

      def set_account
        @account = Current.user.account
        unless @account&.persisted?
          render json: { error: "Account not found" }, status: :not_found
        end
      end

      def account_location_params
        params.require(:account_location).permit(:role, :location_id, :visibility)
      end

      def retry_once
        @_retry_count ||= 0
        if @_retry_count < 1
          @_retry_count += 1
          create
        end
      end
    end
  end
end