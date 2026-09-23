import { Knex } from 'knex';

/**
 * Admin Student Module — report moderation. Records who resolved a
 * student_reports row (reviewed / dismissed), when, and an optional note.
 */
export async function up(knex: Knex): Promise<void> {
  const hasResolvedBy = await knex.schema.hasColumn('student_reports', 'resolved_by');
  if (hasResolvedBy) return;

  await knex.schema.alterTable('student_reports', (t) => {
    t.uuid('resolved_by').nullable().references('id').inTable('users').onDelete('SET NULL');
    t.timestamp('resolved_at', { useTz: true }).nullable();
    t.text('admin_note').nullable();
  });
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.alterTable('student_reports', (t) => {
    t.dropColumn('admin_note');
    t.dropColumn('resolved_at');
    t.dropColumn('resolved_by');
  });
}
