import { Knex } from 'knex';

// ALTER TYPE ... ADD VALUE cannot run inside a transaction block.
export const config = { transaction: false };

export async function up(knex: Knex): Promise<void> {
  for (const value of ['STUDENT_MENTOR_APPROVED', 'STUDENT_MENTOR_REJECTED']) {
    await knex.raw(`ALTER TYPE notification_type ADD VALUE IF NOT EXISTS '${value}';`);
  }
}

export async function down(): Promise<void> {
  // Postgres cannot drop a single enum value; intentionally a no-op.
}
