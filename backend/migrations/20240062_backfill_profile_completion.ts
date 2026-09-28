import { Knex } from 'knex';

/**
 * Recalculates users.profile_completion with the 9-field definition in
 * src/modules/users/profile-completion.ts (First Name, Last Name, Profile
 * Photo, Country, Region/State, City, Bio, Phone, Email — each 1/9).
 *
 * The column used to be recalculated only when a user edited their profile,
 * so everyone who never opened the profile editor was stored as 0% despite
 * having a phone, country, etc. from registration. The API now derives the
 * value live; this keeps the stored column truthful for anything that reads
 * it directly. Written as frozen SQL (not an import of app code) so this
 * migration's meaning never changes after it has run.
 *
 * First/Last Name come from the single display_name: first word / anything
 * after it — i.e. a trimmed display_name containing whitespace has a last name.
 */
export async function up(knex: Knex): Promise<void> {
  await knex.raw(`
    UPDATE users SET profile_completion = ROUND(100.0 * (
        (CASE WHEN btrim(coalesce(display_name, '')) <> ''           THEN 1 ELSE 0 END)
      + (CASE WHEN btrim(coalesce(display_name, '')) ~ '\\s'         THEN 1 ELSE 0 END)
      + (CASE WHEN btrim(coalesce(avatar, '')) <> ''                 THEN 1 ELSE 0 END)
      + (CASE WHEN country_id IS NOT NULL OR btrim(coalesce(country, '')) <> ''  THEN 1 ELSE 0 END)
      + (CASE WHEN state_id   IS NOT NULL OR btrim(coalesce(state, '')) <> ''    THEN 1 ELSE 0 END)
      + (CASE WHEN city_id    IS NOT NULL OR btrim(coalesce(location, '')) <> '' THEN 1 ELSE 0 END)
      + (CASE WHEN btrim(coalesce(bio, '')) <> ''                    THEN 1 ELSE 0 END)
      + (CASE WHEN btrim(coalesce(phone_no, '')) <> ''               THEN 1 ELSE 0 END)
      + (CASE WHEN btrim(coalesce(email, '')) <> ''                  THEN 1 ELSE 0 END)
    ) / 9)
  `);
}

export async function down(): Promise<void> {
  // Data-only backfill — the previous values were stale, so there is nothing
  // meaningful to restore. The API derives the percentage live either way.
}
