import { Knex } from 'knex';

/**
 * Admin-flaggable "Critical" business categories. A business submitted under
 * a critical category is prioritised on the Admin Approval page's Business
 * tab (listed first, highlighted, and filterable) so admins review it sooner.
 * Every existing category defaults to non-critical.
 */
export async function up(knex: Knex): Promise<void> {
  const hasColumn = await knex.schema.hasColumn('business_categories', 'is_critical');
  if (!hasColumn) {
    await knex.schema.alterTable('business_categories', (t) => {
      t.boolean('is_critical').notNullable().defaultTo(false);
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  const hasColumn = await knex.schema.hasColumn('business_categories', 'is_critical');
  if (hasColumn) {
    await knex.schema.alterTable('business_categories', (t) => {
      t.dropColumn('is_critical');
    });
  }
}
