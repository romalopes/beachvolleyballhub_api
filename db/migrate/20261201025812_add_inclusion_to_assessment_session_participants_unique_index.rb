class AddInclusionToAssessmentSessionParticipantsUniqueIndex < ActiveRecord::Migration[8.1]
  def change
    # Remove the old unique index on [assessment_session_id, player_profile_id]
    remove_index :assessment_session_participants,
                 name: "index_session_participants_on_session_and_player"

    # Add new unique index including inclusion to allow same player to be
    # both included and excluded in the same session (for merge conflict resolution)
    add_index :assessment_session_participants,
              [:assessment_session_id, :player_profile_id, :inclusion],
              unique: true,
              name: "index_session_participants_on_session_player_inclusion"
  end
end
