import { Knex } from 'knex';

// ALTER TYPE ... ADD VALUE cannot run inside a transaction block.
export const config = { transaction: false };

/**
 * Per-user conversation settings and message reports:
 *  - chat_conversation_settings: `muted` silences push for that conversation; `hidden_at` removes it from the
 *    user's inbox until a newer message arrives (the other person never sees either).
 *  - report_target_type gains CHAT_MESSAGE so a member can report a message they received.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasTable('chat_conversation_settings'))) {
    await knex.schema.createTable('chat_conversation_settings', (t) => {
      t.uuid('conversation_id').notNullable().references('id').inTable('chat_conversations').onDelete('CASCADE');
      t.uuid('user_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.boolean('muted').notNullable().defaultTo(false);
      t.timestamp('hidden_at', { useTz: true }).nullable();
      t.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      t.primary(['conversation_id', 'user_id']);
      t.index(['user_id']);
    });
  }
  await knex.raw(`ALTER TYPE report_target_type ADD VALUE IF NOT EXISTS 'CHAT_MESSAGE'`);
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.dropTableIfExists('chat_conversation_settings');
  // Postgres cannot drop a single enum value; CHAT_MESSAGE stays in report_target_type.
}
