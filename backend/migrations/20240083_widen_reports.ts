import { Knex } from 'knex';

// ALTER TYPE ... ADD VALUE cannot run inside a transaction block.
export const config = { transaction: false };

export async function up(knex: Knex): Promise<void> {
  const values = ['USER', 'BUSINESS', 'JOB', 'COMMUNITY', 'EVENT'];
  for (const value of values) {
    await knex.raw(`ALTER TYPE report_target_type ADD VALUE IF NOT EXISTS '${value}';`);
  }

  const hasResolvedBy = await knex.schema.hasColumn('reports', 'resolved_by');
  if (!hasResolvedBy) {
    await knex.schema.alterTable('reports', (t) => {
      t.uuid('resolved_by').nullable().references('id').inTable('users').onDelete('SET NULL');
      t.timestamp('resolved_at', { useTz: true }).nullable();
      t.text('admin_note').nullable();
      t.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      t.index(['target_type', 'target_id']);
      t.index(['status']);
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  const hasResolvedBy = await knex.schema.hasColumn('reports', 'resolved_by');
  if (hasResolvedBy) {
    await knex.schema.alterTable('reports', (t) => {
      t.dropIndex(['status']);
      t.dropIndex(['target_type', 'target_id']);
      t.dropColumn('updated_at');
      t.dropColumn('admin_note');
      t.dropColumn('resolved_at');
      t.dropColumn('resolved_by');
    });
  }
  // Postgres has no built-in support for dropping single enum values;
  // reversing the ALTER TYPE additions isn't worth recreating the enum for.
}
