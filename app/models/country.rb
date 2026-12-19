# Countries of the world, seeded from ISO 3166-1 with a flag for
# beach-volleyball-producing nations (is_bvb_country).
#
# The seed file (db/seeds/countries.rb) loads ~200 countries: all with
# population > 1M plus the BVB-producing nations. The table is read-heavy
# and written only during seeding or admin maintenance.
class Country < ApplicationRecord
  # Normalise the ISO alpha-2 code: upcase, strip, reject blanks.
  normalizes :code, with: ->(value) { value.to_s.strip.upcase.presence }

  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :code,
            presence: true,
            length: { is: 2 },
            format: { with: /\A[A-Z]{2}\z/, message: "must be an ISO 3166-1 alpha-2 code" },
            uniqueness: { case_sensitive: false }
  validates :continent, presence: true
  validates :is_bvb_country, inclusion: { in: [true, false] }

  scope :bvb, -> { where(is_bvb_country: true) }
  scope :by_continent, ->(continent) { where(continent: continent) }
  scope :ordered, -> { order(:name) }

  def self.find_by_code(code)
    find_by(code: code.to_s.strip.upcase)
  end

  def self.bvb_codes
    bvb.pluck(:code)
  end
end