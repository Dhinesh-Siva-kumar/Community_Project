import { Knex } from 'knex';

/**
 * device_tokens — FCM registration tokens for mobile push. One row per
 * token (a token belongs to exactly one user at a time; re-registering it
 * under another user, e.g. after a shared-device login, moves it).
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasTable('device_tokens'))) {
    await knex.schema.createTable('device_tokens', (t) => {
      t.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
      t.uuid('user_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.string('token', 512).notNullable().unique();
      t.string('platform', 16).notNullable();
      t.timestamp('last_seen_at').notNullable().defaultTo(knex.fn.now());
      t.timestamp('created_at').notNullable().defaultTo(knex.fn.now());

      t.index('user_id');
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.dropTableIfExists('device_tokens');
}
