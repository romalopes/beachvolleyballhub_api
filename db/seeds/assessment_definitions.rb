# Seed Assessment Definitions (exported from the database).
# Run with: bin/rails runner db/seeds/assessment_definitions.rb
# Called from db/seeds.rb.
#
# Definitions are matched by name and created only when absent, so an existing
# definition (and the results or sessions that reference it) is never rewritten
# by a reseed. Disciplines and custom disciplines are resolved by name.

definitions = [
  {
    name: "Standard Assessment",
    description: nil,
    status: "active",
    categories: [
      { discipline: "Serve", weight: 10, position: 0 },
      { discipline: "Reception", weight: 25, position: 1 },
      { discipline: "Set", weight: 15, position: 2 },
      { discipline: "Attack", weight: 20, position: 3 },
      { discipline: "Defence", weight: 10, position: 4 },
      { discipline: "Block", weight: 5, position: 5 },
      { custom_discipline: "Playability", weight: 10, position: 6 },
      { custom_discipline: "Attitude", weight: 5, position: 7 }
    ]
  },
  {
    # Name preserved exactly as it exists in the database.
    name: "Simplified Assessemtn",
    description: nil,
    status: "active",
    categories: [
      { discipline: "Serve", weight: 10, position: 0 },
      { discipline: "Reception", weight: 30, position: 1 },
      { discipline: "Set", weight: 25, position: 2 },
      { discipline: "Attack", weight: 25, position: 3 },
      { discipline: "Block", weight: 10, position: 4 }
    ]
  }
]

owner = User.find_by(email_address: "romalopes@yahoo.com.br")

definitions.each do |definition_data|
  definition = AssessmentDefinition.find_or_initialize_by(name: definition_data[:name])
  next if definition.persisted?

  definition.assign_attributes(
    description: definition_data[:description],
    status: definition_data[:status],
    created_by: owner
  )

  definition_data[:categories].each do |category_data|
    if category_data[:custom_discipline]
      custom_discipline = DisciplineCustom.find_or_create_by!(
        name: category_data[:custom_discipline],
        created_by: owner
      ) do |row|
        row.visibility = "shared"
      end

      definition.assessment_categories.build(
        discipline_custom: custom_discipline,
        weight: category_data[:weight],
        position: category_data[:position]
      )
    else
      discipline = Discipline.find_or_create_by!(name: category_data[:discipline])

      definition.assessment_categories.build(
        discipline: discipline,
        weight: category_data[:weight],
        position: category_data[:position]
      )
    end
  end

  definition.save!
end

puts "Seeded #{AssessmentDefinition.count} assessment definitions and #{AssessmentCategory.count} assessment categories"
