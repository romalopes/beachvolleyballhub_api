# Profile history entry CRUD for owner-managed self-reported entries.
class Api::V1::ProfileHistoryEntriesController < ApplicationController
  before_action :require_authentication
  before_action :set_entry, only: %i[update destroy]

  # POST /api/v1/me/public_profile/history_entries
  def create
    entry = current_account.profile_history_entries.build(entry_params)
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
    @entry = current_account.profile_history_entries.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Not found" }, status: :not_found
  end

  def entry_params
    params.require(:profile_history_entry).permit(
      :kind, :title, :partner_name, :result, :division_label,
      :starts_on, :ends_on, :position, :notes, :visibility,
      :player_profile_id, :coach_profile_id, :organisation_id
    )
  end
end