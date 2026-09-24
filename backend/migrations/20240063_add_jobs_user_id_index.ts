import { Knex } from 'knex';

/**
 * jobs.user_id is the job's creator (the authenticated account that posted
 * it — never the employer/company typed into the form). It already carries a
 * NOT NULL foreign key to users, but Postgres doesn't index foreign keys
 * automatically; the Admin job-owner lookups, "my jobs" lists and account
 * moderation (all of a user's jobs) filter on it, so index it.
 */
export async function up(knex: Knex): Promise<void> {
  await knex.raw('CREATE INDEX IF NOT EXISTS jobs_user_id_idx ON jobs (user_id);');
}

export async function down(knex: Knex): Promise<void> {
  await knex.raw('DROP INDEX IF EXISTS jobs_user_id_idx;');
}
