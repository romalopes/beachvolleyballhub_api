require "test_helper"

# Temporary debug: find where the fixture-loaded friendship comes from.
class DebugFriendshipTest < ActiveSupport::TestCase
  test "traces friendship creation" do
    count_before = Friendship.count
    rows_before = Friendship.all.map { |r| [r.id, r.requester_account_id, r.recipient_account_id, r.status] }

    # Subscribe to SQL notifications and try creating the same pair
    events = []
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      sql = payload[:sql].to_s
      events << sql if sql.include?("friendships") && (sql.include?("INSERT") || sql.include?("SELECT"))
    end
    alice = accounts(:one)
    f = Friendship.new(requester_account: alice, recipient_account: accounts(:two), status: "accepted", responded_at: Time.current)
    valid = f.valid?
    errors = f.errors.full_messages
    f.save
  rescue StandardError => e
    error_class = e.class
    error_message = e.message
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
    report = <<~REPORT
      count_before=#{count_before}
      rows_before=#{rows_before.inspect}
      valid=#{valid}
      errors=#{errors.inspect}
      error_class=#{error_class}
      error_message=#{error_message}
      count_after=#{Friendship.count}
      INSERTS:
      #{events.select { |s| s.include?('INSERT') }.join("\n---\n")}
    REPORT
    File.write("/tmp/debug_friendship.log", report)
  end
end
