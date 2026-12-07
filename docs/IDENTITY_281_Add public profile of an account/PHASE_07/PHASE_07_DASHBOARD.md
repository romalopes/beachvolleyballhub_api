# Phase 7 — Sports Dashboard

## Goal
Aggregate visible player and coach information into a useful overview on the public profile page.

## Backend Changes

### AccountProfile Model (`app/models/account_profile.rb`)

#### dashboard_summary(viewer)
Returns aggregated statistics grouped by kind for both player and coach portfolios.

```ruby
def dashboard_summary(viewer)
  {
    player: player_portfolio(viewer).tap do |entries|
      entries.group_by(&:kind).transform_values! { |kinds| kinds.size }
    end,
    coach: coach_portfolio(viewer).tap do |entries|
      entries.group_by(&:kind).transform_values! { |kinds| kinds.size }
    end,
  }
end
```

#### player_portfolio(viewer)
Returns visible player portfolio entries (history entries + official tournament/training data).

#### coach_portfolio(viewer)
Returns visible coach portfolio entries (history entries + official coaching data).

### ProfileHistoryEntry Scope
- `visible_public(viewer)` - Returns entries visible to the given viewer

### Controller
`PublicProfilesController#dashboard` returns the dashboard summary.

## Frontend Changes

### Component: PublicProfileDashboard.tsx
- Stat cards showing counts by kind (tournaments, trainings, achievements, etc.)
- Official vs self-reported split display ("8 official · 16 self-reported")
- Year histogram/activity timeline
- Role selector when account has both player and coach profiles
- Empty states that don't imply "no experience"

### Page Integration
- `PublicProfile.tsx` includes dashboard as a tab
- `PublicProfilesController#dashboard` endpoint returns aggregated data

## API Endpoint
- `GET /profiles/:slug/dashboard` - Returns dashboard summary JSON

## Data Sources

### Player Dashboard
- Official tournament participations (from TournamentParticipation)
- Official training sessions (from TrainingSessionParticipant, opt-in only)
- Self-reported history entries (ProfileHistoryEntry)
- Official skill level (from PlayerProfile.official_skill_level*)

### Coach Dashboard
- Coaching experience (ProfileHistoryEntry kind: experience)
- Teams coached (PlayerCoach relationships)
- Players coached (privacy-filtered)
- Training sessions conducted (AssessmentSession)
- Qualifications/certifications (ProfileHistoryEntry kind: qualification)
- Achievements (ProfileHistoryEntry kind: achievement)

## Privacy
- All counts derived from `visible_public` scope
- Hidden records never affect totals, charts, or date ranges
- Official vs self-reported distinction preserved in UI

## Frontend Component
- `PublicProfileDashboard.tsx` - Main dashboard component
- Reusable stat card components
- Responsive year histogram chart
- Accessible color contrast and keyboard navigation

## API Response Format
```json
{
  "dashboard": {
    "player": {
      "tournament": 8,
      "training": 24,
      "achievement": 3,
      "official_vs_self_reported": "5 official · 3 self-reported"
    },
    "coach": {
      "experience": 12,
      "qualification": 4,
      "achievement": 2,
      "official_vs_self_reported": "10 official · 8 self-reported"
    }
  }
}
```

## Future Enhancements
- Interactive charts (Chart.js or similar)
- Export to PDF/CSV
- Comparative analytics (vs peers)
- Goal tracking integration