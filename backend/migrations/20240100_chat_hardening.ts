import { Knex } from 'knex';

/**
 * Chat hardening:
 *  - chat_messages.client_message_id: client-generated key so a retried send (socket ack timeout,
 *    REST fallback) is stored once instead of twice.
 *  - Inbox indexes: listConversations filters on either participant and sorts by last_message_at.
 *  - Partial index for markDeliveredForUser, which scans undelivered messages on every connect.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('chat_messages', 'client_message_id'))) {
    await knex.schema.alterTable('chat_messages', (t) => {
      t.string('client_message_id', 64).nullable();
    });
  }
  await knex.raw(
    `CREATE UNIQUE INDEX IF NOT EXISTS chat_messages_client_id_uq
       ON chat_messages (conversation_id, sender_id, client_message_id)
       WHERE client_message_id IS NOT NULL`,
  );
  await knex.raw(
    `CREATE INDEX IF NOT EXISTS chat_conversations_a_last_idx ON chat_conversations (user_a_id, last_message_at DESC)`,
  );
  await knex.raw(
    `CREATE INDEX IF NOT EXISTS chat_conversations_b_last_idx ON chat_conversations (user_b_id, last_message_at DESC)`,
  );
  await knex.raw(
    `CREATE INDEX IF NOT EXISTS chat_messages_undelivered_idx ON chat_messages (conversation_id) WHERE delivered_at IS NULL`,
  );
}

export async function down(knex: Knex): Promise<void> {
  await knex.raw('DROP INDEX IF EXISTS chat_messages_undelivered_idx');
  await knex.raw('DROP INDEX IF EXISTS chat_conversations_b_last_idx');
  await knex.raw('DROP INDEX IF EXISTS chat_conversations_a_last_idx');
  await knex.raw('DROP INDEX IF EXISTS chat_messages_client_id_uq');
  if (await knex.schema.hasColumn('chat_messages', 'client_message_id')) {
    await knex.schema.alterTable('chat_messages', (t) => t.dropColumn('client_message_id'));
  }
}
