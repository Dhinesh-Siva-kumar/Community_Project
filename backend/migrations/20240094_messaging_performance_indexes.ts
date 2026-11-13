import { Knex } from 'knex';

// Runs outside a transaction: a failed CREATE EXTENSION (no privilege) must not abort the other indexes.
export const config = { transaction: false };

/**
 * Indexes for the Messages hub at scale:
 *  - community_members(community_id, user_id): "shared communities" joins for suggestions
 *  - chat_conversations(user_*_id, last_message_at DESC): inbox pages sorted by recency
 *  - users trigram indexes: `ILIKE '%term%'` member search (only if pg_trgm can be enabled)
 */
export async function up(knex: Knex): Promise<void> {
  await knex.raw('CREATE INDEX IF NOT EXISTS community_members_community_user_idx ON community_members (community_id, user_id)');
  await knex.raw('CREATE INDEX IF NOT EXISTS chat_conversations_a_recent_idx ON chat_conversations (user_a_id, last_message_at DESC) WHERE last_message_at IS NOT NULL');
  await knex.raw('CREATE INDEX IF NOT EXISTS chat_conversations_b_recent_idx ON chat_conversations (user_b_id, last_message_at DESC) WHERE last_message_at IS NOT NULL');

  try {
    await knex.raw('CREATE EXTENSION IF NOT EXISTS pg_trgm');
    await knex.raw('CREATE INDEX IF NOT EXISTS users_display_name_trgm_idx ON users USING gin (display_name gin_trgm_ops)');
    await knex.raw('CREATE INDEX IF NOT EXISTS users_user_name_trgm_idx ON users USING gin (user_name gin_trgm_ops)');
  } catch (err) {
    console.warn('[migration 20240094] pg_trgm unavailable; member name search will use sequential scans.', err instanceof Error ? err.message : err);
  }
}

export async function down(knex: Knex): Promise<void> {
  await knex.raw('DROP INDEX IF EXISTS users_user_name_trgm_idx');
  await knex.raw('DROP INDEX IF EXISTS users_display_name_trgm_idx');
  await knex.raw('DROP INDEX IF EXISTS chat_conversations_b_recent_idx');
  await knex.raw('DROP INDEX IF EXISTS chat_conversations_a_recent_idx');
  await knex.raw('DROP INDEX IF EXISTS community_members_community_user_idx');
}
