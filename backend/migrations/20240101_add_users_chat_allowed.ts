import { Knex } from 'knex';

/** users.chat_allowed: when false the member is hidden from search/suggestions and cannot be messaged. */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('users', 'chat_allowed'))) {
    await knex.schema.alterTable('users', (t) => {
      t.boolean('chat_allowed').notNullable().defaultTo(true);
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('users', 'chat_allowed')) {
    await knex.schema.alterTable('users', (t) => t.dropColumn('chat_allowed'));
  }
}
