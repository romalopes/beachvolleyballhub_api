# Profile history entry CRUD for owner-managed self-reported entries.
class Api::V1::ProfileHistoryEntriesController < Api::V1::ApplicationController
  before_action :require_authentication
  before_action :set_entry, only: %i[update destroy]

  # GET /api/v1/me/public_profile/history_entries
  def index
    entries = owned_entries.ordered.includes(:player_profile, :coach_profile, :organisation)
    render json: { profile_history_entries: entries.map(&:as_public_json) }
  end

  # POST /api/v1/me/public_profile/history_entries
  def create
    entry = ProfileHistoryEntry.new(entry_params)
    authorize entry
    if entry.save
      render json: { profile_history_entry: entry.as_public_json }, status: :created
    else
      render json: { errors: entry.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # PATCH /api/v1/me/public_profile/history_entries/:id
  def update
    authorize @entry
    if @entry.update(entry_params)
      render json: { profile_history_entry: @entry.as_public_json }
    else
      render json: { errors: @entry.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # DELETE /api/v1/me/public_profile/history_entries/:id
  def destroy
    authorize @entry
    @entry.destroy
    head :no_content
  end

  private

  def set_entry
    @entry = owned_entries.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Not found" }, status: :not_found
  end

  def current_account
    Current.user&.account || (raise Pundit::NotAuthorizedError, "must have an account")
  end

  def owned_entries
    ProfileHistoryEntry.where(player_profile_id: current_account.player_profiles.select(:id)).or(
      ProfileHistoryEntry.where(coach_profile_id: current_account.coach_profiles.select(:id))
    )
  end

  def entry_params
    params.require(:profile_history_entry).permit(
      :kind, :title, :partner_name, :result, :division_label,
      :starts_on, :ends_on, :position, :notes, :visibility,
      :player_profile_id, :coach_profile_id, :organisation_id
    )
  end
end
