import { Knex } from 'knex';

/**
 * Recalculates users.profile_completion with the 8-field definition in
 * src/modules/users/profile-completion.ts: Display Name, Profile Photo,
 * Country, Region/State, City, Bio, Phone, Email — each 1/8.
 *
 * Supersedes 20240062's 9-field backfill, which split Display Name into
 * First/Last Name; the Profile page has no separate Last Name field, so that
 * item could never be completed. The API derives the percentage live anyway;
 * this keeps the stored column truthful. Frozen SQL, not an app-code import,
 * so this migration's meaning never changes after it has run.
 */
export async function up(knex: Knex): Promise<void> {
  await knex.raw(`
    UPDATE users SET profile_completion = ROUND(100.0 * (
        (CASE WHEN btrim(coalesce(display_name, '')) <> ''                         THEN 1 ELSE 0 END)
      + (CASE WHEN btrim(coalesce(avatar, '')) <> ''                               THEN 1 ELSE 0 END)
      + (CASE WHEN country_id IS NOT NULL OR btrim(coalesce(country, '')) <> ''    THEN 1 ELSE 0 END)
      + (CASE WHEN state_id   IS NOT NULL OR btrim(coalesce(state, '')) <> ''      THEN 1 ELSE 0 END)
      + (CASE WHEN city_id    IS NOT NULL OR btrim(coalesce(location, '')) <> ''   THEN 1 ELSE 0 END)
      + (CASE WHEN btrim(coalesce(bio, '')) <> ''                                  THEN 1 ELSE 0 END)
      + (CASE WHEN btrim(coalesce(phone_no, '')) <> ''                             THEN 1 ELSE 0 END)
      + (CASE WHEN btrim(coalesce(email, '')) <> ''                                THEN 1 ELSE 0 END)
    ) / 8)
  `);
}

export async function down(): Promise<void> {
  // Data-only recalculation — nothing meaningful to restore.
}
