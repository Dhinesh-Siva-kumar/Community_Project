import { Knex } from 'knex';

// ALTER TYPE ... ADD VALUE cannot run inside a transaction block on some
// Postgres versions, and the new value cannot be used in the same
// transaction it was added in even on versions that allow it. Knex wraps
// each migration file in its own transaction by default, so this one opts
// out to apply safely regardless of PG version.
export const config = { transaction: false };

export async function up(knex: Knex): Promise<void> {
  await knex.raw(`ALTER TYPE user_role ADD VALUE IF NOT EXISTS 'SUPER_ADMIN';`);
}

export async function down(): Promise<void> {
  // Postgres has no DROP VALUE for enums — removing it would require
  // rebuilding the type (rename, recreate without the value, cast the
  // column, drop the old type). Not supported; this migration is one-way.
}
