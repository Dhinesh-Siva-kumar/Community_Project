import { Knex } from 'knex';

// ALTER TYPE ... ADD VALUE cannot run inside a transaction block.
export const config = { transaction: false };

/**
 * Lets the shared reports and notifications tables carry reels:
 *  - reports can target a reel or a reel comment;
 *  - notifications gain the reel lifecycle and engagement types.
 */
export async function up(knex: Knex): Promise<void> {
  for (const value of ['REEL', 'REEL_COMMENT']) {
    await knex.raw(`ALTER TYPE report_target_type ADD VALUE IF NOT EXISTS '${value}';`);
  }

  const notificationTypes = [
    'REEL_READY',
    'REEL_FAILED',
    'REEL_PENDING',
    'REEL_APPROVED',
    'REEL_REJECTED',
    'REEL_REMOVED',
    'NEW_REEL_LIKE',
    'NEW_REEL_COMMENT',
  ];
  for (const value of notificationTypes) {
    await knex.raw(`ALTER TYPE notification_type ADD VALUE IF NOT EXISTS '${value}';`);
  }
}

export async function down(): Promise<void> {
  // Postgres has no built-in support for dropping single enum values;
  // reversing the ALTER TYPE additions isn't worth recreating the enums for.
}
