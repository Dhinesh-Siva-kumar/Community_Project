import { Knex } from 'knex';

/**
 * A chat message may carry one shared reel (sent from the reel's Share menu).
 * Only the id is stored: the card (cover, caption, author) is read from the
 * reel each time, so a reel that is later hidden or deleted shows as
 * unavailable instead of leaking its cover.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('chat_messages', 'shared_reel_id'))) {
    await knex.schema.alterTable('chat_messages', (t) => {
      t.uuid('shared_reel_id').nullable().references('id').inTable('reels').onDelete('SET NULL');
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('chat_messages', 'shared_reel_id')) {
    await knex.schema.alterTable('chat_messages', (t) => t.dropColumn('shared_reel_id'));
  }
}
