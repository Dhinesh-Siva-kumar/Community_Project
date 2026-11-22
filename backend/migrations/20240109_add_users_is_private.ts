import { Knex } from 'knex';

/** users.is_private: when true, a new follower must be accepted (user_follows.status='PENDING' first). */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('users', 'is_private'))) {
    await knex.schema.alterTable('users', (t) => {
      t.boolean('is_private').notNullable().defaultTo(false);
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('users', 'is_private')) {
    await knex.schema.alterTable('users', (t) => t.dropColumn('is_private'));
  }
}
