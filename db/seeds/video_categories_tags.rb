# Seed Video Categories and Video Tags
# Run with: bin/rails runner db/seeds/video_categories_tags.rb
# Called from db/seeds.rb.

# Video Categories
VideoCategory.find_or_create_by!(name: "Technique") { |c| c.position = 0 }
VideoCategory.find_or_create_by!(name: "Drills") { |c| c.position = 1 }
VideoCategory.find_or_create_by!(name: "Strategy") { |c| c.position = 2 }
VideoCategory.find_or_create_by!(name: "Serve") { |c| c.position = 3 }
VideoCategory.find_or_create_by!(name: "Reception") { |c| c.position = 4 }
VideoCategory.find_or_create_by!(name: "Attack") { |c| c.position = 5 }
VideoCategory.find_or_create_by!(name: "Block") { |c| c.position = 6 }
VideoCategory.find_or_create_by!(name: "Defense") { |c| c.position = 7 }
VideoCategory.find_or_create_by!(name: "Match Analysis") { |c| c.position = 8 }
VideoCategory.find_or_create_by!(name: "Coaching") { |c| c.position = 9 }
puts "Seeded #{VideoCategory.count} video categories"

# Video Tags
VideoTag.find_or_create_by!(name: "Beginner") { |c| c.position = 0 }
VideoTag.find_or_create_by!(name: "Intermediate") { |c| c.position = 1 }
VideoTag.find_or_create_by!(name: "Advanced") { |c| c.position = 2 }
puts "Seeded #{VideoTag.count} video tags"
