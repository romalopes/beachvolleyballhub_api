module Sluggable
  extend ActiveSupport::Concern

  included do
    # Slug is generated on creation only, not on subsequent saves
    # The canonical slug is set after initial save in a callback
    before_create :generate_slug_on_create
  end

  class_methods do
    # Source column for slug generation (e.g., :name, :title)
    # Must be set by the including model
    def source_column(column = nil)
      @source_column = column if column
      @source_column
    end

    # Maximum slug length to prevent excessively long URLs
    def max_slug_length
      60
    end
  end

  private

  # Generate slug only on record creation, never on update
  def generate_slug_on_create
    return if persisted? && !new_record?

    # Only generate if slug is not already set
    return if slug.present?

    # Use the source column to generate the base slug
    column = self.class.source_column
    return unless column

    # Normalise the source value
    base = public_send(column).to_s.parameterize
    base = "item" if base.blank?

    # Truncate to max length, preserving hyphenated structure
    self.slug = truncate_slug(base, self.class.max_slug_length)

    # Ensure uniqueness with deterministic suffixes
    ensure_slug_uniqueness
  end

  # Truncate slug while preserving readability
  def truncate_slug(base, max_length)
    return base if base.length <= max_length

    # Remove the last word and add ellipsis-style truncation
    trimmed = base[0..(max_length - 10)]
    trimmed = trimmed.rstrip.sub(/-.*$/, '')
    trimmed.present? ? trimmed : first_available_slug(base)
  end

  # Find first available slug following deterministic pattern
  def ensure_slug_uniqueness
    return if !slug_taken?

    # Try with deterministic suffixes: slug, slug-2, slug-3, etc.
    count = 1
    original_slug = slug

    while slug_taken?
      count += 1
      # Use hyphenated suffix format for readability
      candidate = if slug.include?('-')
        "#{$1}-#{count}" if slug =~ /^(.+)-#{count}\z/
        "#{slug}-#{count}"
      else
        "#{slug}-#{count}"
      end

      self.slug = candidate

      # Safety limit to prevent infinite loops
      break if count > 999

      # Re-evaluate truncation if we've added a suffix
      if slug.length > self.class.max_slug_length
        self.slug = truncate_slug(original_slug, self.class.max_slug_length) + "-#{count}"
      end
    end
  end

  # Check if slug is taken by another record
  def slug_taken?
    scope = self.class.where(slug: slug)
    scope = scope.where.not(id: id) if persisted?
    scope.exists?
  end

  # Scope resolver for finding records by slug, ID, or alias
  # Used by controllers to resolve resources safely
  def self.resolve_resource(identifier, resource_class, current_account = nil)
    # Try as numeric ID first
    begin
      id = identifier.to_i
      if id > 0
        record = resource_class.find_by(id: id)
        return record if record && authorized?(record, current_account)
      end
    rescue ArgumentError
      # Not a valid numeric ID, continue to slug resolution
    end

    # Try as canonical slug
    record = resource_class.find_by(slug: identifier)
    return record if record && authorized?(record, current_account)

    # Try as historical alias
    record = resource_class.find_by_alias(identifier)
    return record if record && authorized?(record, current_account)

    # Record not found
    nil
  end

  # Authorisation check for resolved records
  def self.authorized?(record, current_account)
    return true unless current_account
    # Implement model-specific authorisation
    # Default: record belongs to or is visible by the current account
    record.account == current_account || record.visible_to?(current_account)
  end
end
