import { Knex } from 'knex';

/**
 * Adds communities.is_readonly — marks an official, locked community (e.g.
 * the worldwide "Tamilya" community created by
 * scripts/create-tamilya-community.ts). In a read-only community only admins
 * can post, like or comment, and members can never leave it.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('communities', 'is_readonly'))) {
    await knex.schema.alterTable('communities', (t) => {
      t.boolean('is_readonly').notNullable().defaultTo(false);
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('communities', 'is_readonly')) {
    await knex.schema.alterTable('communities', (t) => t.dropColumn('is_readonly'));
  }
}
