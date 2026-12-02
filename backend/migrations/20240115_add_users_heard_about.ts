import { Knex } from 'knex';

/**
 * users.heard_about: the answer to "How did you hear about Tamilya" on the web
 * registration form (a code from common/dto/heard-about.ts). Nullable: older users,
 * Google sign-ups and the mobile app don't send it.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('users', 'heard_about'))) {
    await knex.schema.alterTable('users', (t) => {
      t.string('heard_about', 30).nullable();
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('users', 'heard_about')) {
    await knex.schema.alterTable('users', (t) => t.dropColumn('heard_about'));
  }
}
