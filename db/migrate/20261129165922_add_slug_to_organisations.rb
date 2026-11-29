class AddSlugToOrganisations < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    # slug column already exists on organisations table;
    # ensure unique index is in place for slug uniqueness using CONCURRENTLY
    # to avoid table locking. CREATE INDEX CONCURRENTLY cannot run inside a
    # transaction block, so we use reversible with execute directly.
    reversible do |dir|
      dir.up do
        execute "CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS index_organisations_on_slug ON organisations (slug)"
      end
      dir.down do
        execute "DROP INDEX IF EXISTS index_organisations_on_slug"
      end
    end
  end

  def down
    # reversible handles both directions
  end
end