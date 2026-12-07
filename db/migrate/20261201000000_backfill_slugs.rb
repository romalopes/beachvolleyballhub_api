class BackfillSlugs < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    # Backfill accounts.slug from full_name (via contact_detail)
    say_with_time "Backfilling account slugs" do
      Account.find_each(batch_size: 500) do |account|
        next if account.slug.present?
        name = account.full_name.to_s.split.join(" ").presence || "account-#{account.id}"
        slug = name.parameterize
        slug = truncate_slug(slug, 60)
        # Ensure uniqueness with -2, -3 suffix
        candidate = slug
        3.times do |i|
          break unless Account.where(slug: candidate).exists?
          candidate = "#{slug}-#{i + 2}"
        end
        account.update_column(:slug, candidate)
      end
    end

    # Backfill player_profiles.slug from display_name
    say_with_time "Backfilling player profile slugs" do
      PlayerProfile.find_each(batch_size: 500) do |profile|
        next if profile.slug.present?
        name = profile.display_name.to_s.split.join(" ").presence || "profile-#{profile.id}"
        slug = name.parameterize
        slug = truncate_slug(slug, 60)
        candidate = slug
        3.times do |i|
          break unless PlayerProfile.where(slug: candidate).exists?
          candidate = "#{slug}-#{i + 2}"
        end
        profile.update_column(:slug, candidate)
      end
    end

    # Backfill coach_profiles.slug from display_name
    say_with_time "Backfilling coach profile slugs" do
      CoachProfile.find_each(batch_size: 500) do |profile|
        next if profile.slug.present?
        name = profile.display_name.to_s.split.join(" ").presence || "coach-profile-#{profile.id}"
        slug = name.parameterize
        slug = truncate_slug(slug, 60)
        candidate = slug
        3.times do |i|
          break unless CoachProfile.where(slug: candidate).exists?
          candidate = "#{slug}-#{i + 2}"
        end
        profile.update_column(:slug, candidate)
      end
    end

    # Ensure organisations have slug and unique index
    say_with_time "Ensuring organisation slugs and index" do
      Organisation.find_each(batch_size: 500) do |org|
        next if org.slug.present?
        org.update_column(:slug, org.name.to_s.parameterize.truncate(60, separator: "-"))
      end
      reversible do |dir|
        dir.up do
          execute "CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS index_organisations_on_slug ON organisations (slug)" if
            ActiveRecord::Base.connection.index_name_exists?(:organisations, :index_organisations_on_slug) == false
        end
        dir.down do
          execute "DROP INDEX IF EXISTS index_organisations_on_slug" if
            ActiveRecord::Base.connection.index_exists?(:organisations, :index_organisations_on_slug, name: "index_organisations_on_slug")
        end
      end
    end

    # Backfill tournaments.slug from name
    say_with_time "Backfilling tournament slugs" do
      Tournament.find_each(batch_size: 500) do |t|
        next if t.slug.present?
        name = t.name.to_s.split.join(" ").presence || "tournament-#{t.id}"
        slug = name.parameterize
        slug = truncate_slug(slug, 60)
        candidate = slug
        3.times do |i|
          break unless Tournament.where(slug: candidate).exists?
          candidate = "#{slug}-#{i + 2}"
        end
        t.update_column(:slug, candidate)
      end
    end

    # Backfill training_sessions.slug from title
    say_with_time "Backfilling training session slugs" do
      TrainingSession.find_each(batch_size: 500) do |s|
        next if s.slug.present?
        title = s.title.to_s.split.join(" ").presence || "session-#{s.id}"
        slug = title.parameterize
        slug = truncate_slug(slug, 60)
        candidate = slug
        3.times do |i|
          break unless TrainingSession.where(slug: candidate).exists?
          candidate = "#{slug}-#{i + 2}"
        end
        s.update_column(:slug, candidate)
      end
    end

    # Final verification
    say_with_time "Slug uniqueness verification" do
      raise "Duplicate account slugs" unless Account.where.not(slug: nil).group(:slug).having("count(*) > 1").count.empty?
      raise "Duplicate player profile slugs" unless PlayerProfile.where.not(slug: nil).group(:slug).having("count(*) > 1").count.empty?
      raise "Duplicate coach profile slugs" unless CoachProfile.where.not(slug: nil).group(:slug).having("count(*) > 1").count.empty?
      raise "Duplicate tournament slugs" unless Tournament.where.not(slug: nil).group(:slug).having("count(*) > 1").count.empty?
      raise "Duplicate training session slugs" unless TrainingSession.where.not(slug: nil).group(:slug).having("count(*) > 1").count.empty?
    end
  end

  private

  def truncate_slug(base, max_length)
    return base if base.length <= max_length
    trimmed = base[0..(max_length - 10)]
    trimmed = trimmed.rstrip.sub(/-.*$/, '')
    trimmed.present? ? trimmed : first_available_slug(base)
  end

  def first_available_slug(base)
    base.parameterize + "-1"
  end
end