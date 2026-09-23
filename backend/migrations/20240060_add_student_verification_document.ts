import { Knex } from 'knex';

/**
 * Optional proof of student status attached at registration (student ID card
 * / enrolment letter). The file itself lives in a PRIVATE directory outside
 * the public /uploads static root; only its generated filename is stored
 * here, and it's streamed back solely to the owner or an admin.
 */
export async function up(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('student_profiles', 'verification_document')) return;

  await knex.schema.alterTable('student_profiles', (t) => {
    t.string('verification_document', 100).nullable();
    t.string('verification_document_name', 255).nullable();
    t.string('verification_document_mime', 60).nullable();
  });
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.alterTable('student_profiles', (t) => {
    t.dropColumn('verification_document_mime');
    t.dropColumn('verification_document_name');
    t.dropColumn('verification_document');
  });
}
