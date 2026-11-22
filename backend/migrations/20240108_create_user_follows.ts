import { Knex } from 'knex';

/**
 * user_follows — one-directional follow relationships. status is 'PENDING' for a request against
 * a private account (users.is_private) or 'ACCEPTED' otherwise/once approved. No 'DECLINED' state:
 * rejecting a request deletes the row so the requester can try again later.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasTable('user_follows'))) {
    await knex.schema.createTable('user_follows', (t) => {
      t.uuid('follower_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.uuid('following_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.string('status').notNullable();
      t.timestamp('created_at').notNullable().defaultTo(knex.fn.now());
      t.timestamp('responded_at').nullable();

      t.primary(['follower_id', 'following_id']);
      t.index(['following_id', 'status']);
      t.index(['follower_id', 'status']);
      t.check("status in ('PENDING', 'ACCEPTED')", [], 'user_follows_status_check');
      t.check('follower_id <> following_id', [], 'user_follows_no_self_follow');
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.dropTableIfExists('user_follows');
}
