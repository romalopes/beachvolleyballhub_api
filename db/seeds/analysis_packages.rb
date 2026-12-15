# Seed Analysis Packages (IDENTITY-265)
# Run with: bin/rails runner db/seeds/analysis_packages.rb
# Called from db/seeds.rb.

packages = [
  {
    key: "complimentary",
    name: "Complimentary Review",
    description: "Free introductory analysis for new users",
    price_cents: 0,
    max_videos: 1,
    max_duration_minutes: 30,
    includes_written_report: true,
    includes_annotated_video: false,
    includes_consultation: false,
    turnaround_days: 14,
    active: false,
    position: 0
  },
  {
    key: "single_match",
    name: "Written Analysis",
    description: "Analysis of one match with written feedback",
    price_cents: 3000,
    max_videos: 1,
    max_duration_minutes: 20,
    includes_written_report: true,
    includes_annotated_video: false,
    includes_consultation: false,
    includes_assessment: true,
    turnaround_days: 7,
    active: true,
    position: 1
  },
  {
    key: "season_review",
    name: "Season Review Package",
    description: "Up to 5 matches with annotated video and consultation",
    price_cents: 10000,
    max_videos: 2,
    max_duration_minutes: 40,
    includes_written_report: true,
    includes_annotated_video: true,
    includes_consultation: false,
    includes_assessment: true,
    turnaround_days: 14,
    active: true,
    position: 2
  }
]

packages.each do |pkg|
  AnalysisPackage.find_or_create_by!(key: pkg[:key]) do |p|
    p.assign_attributes(pkg)
  end
end

puts "Seeded #{AnalysisPackage.count} analysis packages"
