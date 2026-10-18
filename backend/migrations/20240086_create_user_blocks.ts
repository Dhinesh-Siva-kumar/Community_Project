import { Knex } from 'knex';

/**
 * user_blocks — a member hides another member's posts and comments from
 * their own feed (App Store guideline 1.2 / Google Play UGC policy require
 * users to be able to block abusive users). Separate from the admin-level
 * users.is_blocked flag and from Student Connect's student_blocks.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasTable('user_blocks'))) {
    await knex.schema.createTable('user_blocks', (t) => {
      t.uuid('blocker_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.uuid('blocked_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.timestamp('created_at').notNullable().defaultTo(knex.fn.now());

      t.primary(['blocker_id', 'blocked_id']);
      t.index('blocked_id');
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.dropTableIfExists('user_blocks');
}
