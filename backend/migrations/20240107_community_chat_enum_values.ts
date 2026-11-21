import { Knex } from 'knex';

// ALTER TYPE ... ADD VALUE cannot run inside a transaction block.
export const config = { transaction: false };

/** Report target for a community chat message + notification type for @mentions in a community chat. */
export async function up(knex: Knex): Promise<void> {
  await knex.raw(`ALTER TYPE report_target_type ADD VALUE IF NOT EXISTS 'COMMUNITY_CHAT_MESSAGE'`);
  await knex.raw(`ALTER TYPE notification_type ADD VALUE IF NOT EXISTS 'COMMUNITY_CHAT_MENTION'`);
}

export async function down(): Promise<void> {
  // Postgres cannot drop a single enum value; the values stay.
}
