import { Knex } from 'knex';

/**
 * Generic one-to-one chat (not tied to any single feature).
 *
 * chat_conversations — exactly one row per user pair. The pair is stored
 * sorted (user_a_id < user_b_id, enforced by a CHECK) so a unique index on it
 * makes get-or-create race-safe. `context_type`/`context_id` record which
 * feature started the conversation (e.g. 'student_connect' + the connection id).
 *
 * chat_messages — `delivered_at` is stamped when the recipient has a live
 * socket, `read_at` when they open the conversation.
 *
 * Existing Student Connect threads/messages are copied across keeping their
 * ids, so notification links and read state keep working. The old
 * student_chat_* tables are left in place (student_reports still references them).
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasTable('chat_conversations'))) {
    await knex.schema.createTable('chat_conversations', (t) => {
      t.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
      t.uuid('user_a_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.uuid('user_b_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.string('context_type', 40).nullable();
      t.uuid('context_id').nullable();
      t.timestamp('last_message_at').nullable();
      t.string('last_message_preview', 200).nullable();
      t.timestamp('created_at').notNullable().defaultTo(knex.fn.now());

      t.unique(['user_a_id', 'user_b_id']);
      t.index('user_b_id');
      t.index(['context_type', 'context_id']);
    });
    await knex.raw('ALTER TABLE chat_conversations ADD CONSTRAINT chat_conversations_pair_sorted CHECK (user_a_id < user_b_id)');
  }

  if (!(await knex.schema.hasTable('chat_messages'))) {
    await knex.schema.createTable('chat_messages', (t) => {
      t.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
      t.uuid('conversation_id').notNullable()
        .references('id').inTable('chat_conversations').onDelete('CASCADE');
      t.uuid('sender_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.text('body').notNullable();
      t.timestamp('delivered_at').nullable();
      t.timestamp('read_at').nullable();
      t.timestamp('created_at').notNullable().defaultTo(knex.fn.now());

      t.index(['conversation_id', 'created_at']);
    });
    await knex.raw(
      'CREATE INDEX IF NOT EXISTS chat_messages_unread_idx ON chat_messages (conversation_id, sender_id) WHERE read_at IS NULL',
    );
  }

  // Carry over Student Connect chat history (idempotent; ids preserved).
  if (await knex.schema.hasTable('student_chat_threads')) {
    await knex.raw(`
      INSERT INTO chat_conversations (id, user_a_id, user_b_id, context_type, context_id, created_at)
      SELECT t.id, c.user_a_id, c.user_b_id, 'student_connect', c.id, t.created_at
      FROM student_chat_threads t
      JOIN student_connections c ON c.id = t.connection_id
      WHERE c.user_a_id < c.user_b_id
      ON CONFLICT DO NOTHING
    `);
    await knex.raw(`
      INSERT INTO chat_messages (id, conversation_id, sender_id, body, read_at, created_at)
      SELECT m.id, m.thread_id, m.sender_user_id, m.body, m.read_at, m.created_at
      FROM student_chat_messages m
      WHERE EXISTS (SELECT 1 FROM chat_conversations cc WHERE cc.id = m.thread_id)
      ON CONFLICT DO NOTHING
    `);
    await knex.raw(`
      UPDATE chat_conversations cc
      SET last_message_at = l.created_at, last_message_preview = LEFT(l.body, 200)
      FROM (
        SELECT DISTINCT ON (conversation_id) conversation_id, created_at, body
        FROM chat_messages ORDER BY conversation_id, created_at DESC
      ) l
      WHERE l.conversation_id = cc.id AND cc.last_message_at IS NULL
    `);
  }
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.dropTableIfExists('chat_messages');
  await knex.schema.dropTableIfExists('chat_conversations');
}
