import { Knex } from 'knex';

// Student Mentor layer on top of student_profiles. A student is NOT a mentor
// by default: mentor_status starts at 'none' and only an admin approval moves
// it to 'verified'. mentor_available is kept (existing filters use it) but is
// now only ever true for verified mentors.
const GUIDANCE_KEYS = [
  'choosing_university', 'choosing_course', 'entry_requirements',
  'application_process', 'required_documents', 'admission_process',
  'visa_preparation', 'pre_departure',
  'accommodation', 'travel_arrival', 'transport',
  'student_life', 'part_time_work', 'local_community',
];

export async function up(knex: Knex): Promise<void> {
  const add = async (col: string, cb: (t: Knex.AlterTableBuilder) => void) => {
    if (!(await knex.schema.hasColumn('student_profiles', col))) {
      await knex.schema.alterTable('student_profiles', cb);
    }
  };

  await add('course_id', (t) => t.integer('course_id').nullable().references('id').inTable('master_courses').onDelete('SET NULL'));
  await add('graduate_status', (t) => t.string('graduate_status', 20).notNullable().defaultTo('current_student'));
  await add('mentor_status', (t) => t.string('mentor_status', 20).notNullable().defaultTo('none'));
  await add('mentor_rejection_reason', (t) => t.text('mentor_rejection_reason').nullable());
  await add('mentor_applied_at', (t) => t.timestamp('mentor_applied_at', { useTz: true }).nullable());
  await add('mentor_verified_at', (t) => t.timestamp('mentor_verified_at', { useTz: true }).nullable());
  await add('mentor_bio', (t) => t.text('mentor_bio').nullable());
  await add('availability_status', (t) => t.string('availability_status', 20).notNullable().defaultTo('available'));
  await add('guidance_areas', (t) => t.specificType('guidance_areas', 'text[]').notNullable().defaultTo(knex.raw("'{}'")));

  await knex.raw('CREATE INDEX IF NOT EXISTS student_profiles_guidance_areas_gin ON student_profiles USING GIN (guidance_areas)');
  await knex.raw('CREATE INDEX IF NOT EXISTS student_profiles_mentor_status_idx ON student_profiles (mentor_status)');
  await knex.raw('CREATE INDEX IF NOT EXISTS student_profiles_university_id_idx ON student_profiles (university_id)');
  await knex.raw('CREATE INDEX IF NOT EXISTS student_profiles_city_id_idx ON student_profiles (city_id)');

  // Optional topic a prospective student wants guidance on.
  if (!(await knex.schema.hasColumn('student_connection_requests', 'topic'))) {
    await knex.schema.alterTable('student_connection_requests', (t) => t.string('topic', 40).nullable());
  }

  // Best-effort link of existing free-text courses to the catalogue.
  await knex.raw(`
    UPDATE student_profiles sp SET course_id = mc.id
      FROM master_courses mc
     WHERE sp.course_id IS NULL AND lower(mc.name) = lower(sp.course)
  `);

  // Carry over recognisable areas_of_help values (matched case-insensitively
  // against the known keys); anything else stays only in areas_of_help.
  await knex.raw(
    `UPDATE student_profiles
        SET guidance_areas = ARRAY(
          SELECT DISTINCT k FROM unnest(areas_of_help) a
            JOIN unnest(?::text[]) k ON lower(replace(a, ' ', '_')) = k
        )
      WHERE areas_of_help IS NOT NULL AND cardinality(areas_of_help) > 0`,
    [GUIDANCE_KEYS],
  );

  // Trust reset: nobody is auto-verified as a mentor. Verified students who
  // previously flagged themselves available become pending applications; the
  // public mentor flag is cleared until an admin approves.
  await knex.raw(
    `UPDATE student_profiles
        SET mentor_status = 'pending', mentor_applied_at = now()
      WHERE mentor_available = true AND verification_status = 'verified' AND mentor_status = 'none'`,
  );
  await knex.raw(`UPDATE student_profiles SET mentor_available = false WHERE mentor_status <> 'verified'`);
}

export async function down(knex: Knex): Promise<void> {
  await knex.raw('DROP INDEX IF EXISTS student_profiles_guidance_areas_gin');
  await knex.raw('DROP INDEX IF EXISTS student_profiles_mentor_status_idx');
  await knex.raw('DROP INDEX IF EXISTS student_profiles_university_id_idx');
  await knex.raw('DROP INDEX IF EXISTS student_profiles_city_id_idx');
  if (await knex.schema.hasColumn('student_connection_requests', 'topic')) {
    await knex.schema.alterTable('student_connection_requests', (t) => t.dropColumn('topic'));
  }
  const cols = ['course_id', 'graduate_status', 'mentor_status', 'mentor_rejection_reason', 'mentor_applied_at',
    'mentor_verified_at', 'mentor_bio', 'availability_status', 'guidance_areas'];
  for (const c of cols) {
    if (await knex.schema.hasColumn('student_profiles', c)) {
      await knex.schema.alterTable('student_profiles', (t) => t.dropColumn(c));
    }
  }
}
