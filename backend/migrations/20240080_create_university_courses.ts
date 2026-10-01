import { Knex } from 'knex';

// Admin-managed University ↔ Course (+ study level) link. The catalogue
// stays independent of student registrations: rows here exist whether or not
// any student/mentor is attached to them.
export async function up(knex: Knex): Promise<void> {
  if (await knex.schema.hasTable('master_university_courses')) return;

  await knex.schema.createTable('master_university_courses', (t) => {
    t.increments('id').primary();
    t.integer('university_id').notNullable().references('id').inTable('master_universities').onDelete('CASCADE');
    t.integer('course_id').notNullable().references('id').inTable('master_courses').onDelete('CASCADE');
    t.string('study_level', 30).nullable();
    t.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    t.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    t.index(['university_id']);
    t.index(['course_id']);
  });

  // study_level is nullable, so a plain UNIQUE would allow duplicates (NULLs are
  // distinct) — index the COALESCEd value instead.
  await knex.raw(
    `CREATE UNIQUE INDEX master_university_courses_uniq
       ON master_university_courses (university_id, course_id, COALESCE(study_level, ''))`,
  );
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.dropTableIfExists('master_university_courses');
}
