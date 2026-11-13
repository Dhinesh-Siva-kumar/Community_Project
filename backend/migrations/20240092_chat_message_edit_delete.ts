import { Knex } from 'knex';

/**
 * Senders can edit and delete their own chat messages. Deletion is a soft
 * "delete for everyone": the body is blanked and `deleted_at` set, so reports
 * that reference the message id stay valid.
 */
export async function up(knex: Knex): Promise<void> {
  await knex.schema.alterTable('chat_messages', (t) => {
    t.timestamp('edited_at', { useTz: true }).nullable();
    t.timestamp('deleted_at', { useTz: true }).nullable();
  });
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.alterTable('chat_messages', (t) => {
    t.dropColumn('edited_at');
    t.dropColumn('deleted_at');
  });
}
