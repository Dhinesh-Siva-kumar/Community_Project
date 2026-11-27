import { Knex } from 'knex';

/**
 * users.show_presence: when false, this user's online/last-seen is hidden from everyone
 * else, and (WhatsApp-style, reciprocal) this user also stops seeing anyone else's.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('users', 'show_presence'))) {
    await knex.schema.alterTable('users', (t) => {
      t.boolean('show_presence').notNullable().defaultTo(true);
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('users', 'show_presence')) {
    await knex.schema.alterTable('users', (t) => t.dropColumn('show_presence'));
  }
}
