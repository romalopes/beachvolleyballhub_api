# Namespaced route target for owner-managed public-profile history entries.
# Behavior lives in the parent controller so internal workflows can reuse it.
class Api::V1::Me::ProfileHistoryEntriesController < Api::V1::ProfileHistoryEntriesController
end
