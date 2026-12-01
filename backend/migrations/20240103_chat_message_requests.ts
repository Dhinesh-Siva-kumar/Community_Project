import { Knex } from 'knex';

/**
 * Message requests: a new `direct` conversation starts PENDING until the recipient accepts (or replies).
 * Existing rows default to ACCEPTED so nobody's current chats change.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('chat_conversations', 'status'))) {
    await knex.schema.alterTable('chat_conversations', (t) => {
      t.string('status', 16).notNullable().defaultTo('ACCEPTED');
      t.uuid('requested_by').nullable().references('id').inTable('users').onDelete('SET NULL');
      t.timestamp('responded_at', { useTz: true }).nullable();
      t.index(['status']);
    });
    await knex.raw(
      `ALTER TABLE chat_conversations ADD CONSTRAINT chat_conversations_status_check CHECK (status IN ('PENDING','ACCEPTED','DECLINED'))`,
    );
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('chat_conversations', 'status')) {
    await knex.raw('ALTER TABLE chat_conversations DROP CONSTRAINT IF EXISTS chat_conversations_status_check');
    await knex.schema.alterTable('chat_conversations', (t) => {
      t.dropIndex(['status']);
      t.dropColumn('responded_at');
      t.dropColumn('requested_by');
      t.dropColumn('status');
    });
  }
}
