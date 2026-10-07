import { Knex } from 'knex';

/**
 * Reporter-supplied free-text elaboration, most useful when reason = 'OTHER'.
 * Kept separate from `reason` (now a fixed enum) and from `admin_note`
 * (the admin's own note when resolving).
 */
export async function up(knex: Knex): Promise<void> {
  const hasDetails = await knex.schema.hasColumn('reports', 'details');
  if (hasDetails) return;

  await knex.schema.alterTable('reports', (t) => {
    t.text('details').nullable();
  });
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.alterTable('reports', (t) => {
    t.dropColumn('details');
  });
}
