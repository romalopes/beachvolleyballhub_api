# Seed Roles (idempotent)
# Run with: bin/rails runner db/seeds/roles.rb
# Called from db/seeds.rb.

roles = {
  "guest" => "Unauthenticated/public visitor",
  "player" => "Registered beach volleyball player",
  "coach" => "Registered coach who can manage content",
  "admin" => "System administrator"
}

roles.each do |name, description|
  Role.find_or_create_by!(name: name) do |role|
    role.description = description
  end
end

puts "Seeded #{Role.count} roles"
