import { Knex } from 'knex';

/**
 * Usernames and emails become unique case-insensitively ("Jeevitha" and
 * "jeevitha" are the same account). The app now looks both up with
 * LOWER(...) = LOWER(?) (common/user-lookup.ts); these indexes enforce it and
 * keep those lookups fast.
 *
 * Existing case-variant duplicates are NOT renamed automatically — that would silently change someone's
 * login. If any exist, the index for that column is skipped with a warning (see below) instead of failing.
 */
export async function up(knex: Knex): Promise<void> {
  const dupNames = await knex.raw(`
    SELECT LOWER(user_name) AS key,
           json_agg(json_build_object('id', id, 'userName', user_name, 'role', role, 'createdAt', created_at) ORDER BY created_at) AS accounts
      FROM users
     GROUP BY LOWER(user_name)
    HAVING COUNT(*) > 1`);
  const dupEmails = await knex.raw(`
    SELECT LOWER(email) AS key,
           json_agg(json_build_object('id', id, 'userName', user_name, 'email', email, 'createdAt', created_at) ORDER BY created_at) AS accounts
      FROM users
     WHERE email IS NOT NULL
     GROUP BY LOWER(email)
    HAVING COUNT(*) > 1`);

  const names = dupNames.rows as Array<{ key: string; accounts: unknown[] }>;
  const emails = dupEmails.rows as Array<{ key: string; accounts: unknown[] }>;

  // Case-variant duplicates are never renamed automatically (that would silently change someone's
  // login). The index for an affected column is skipped with a warning so the deploy is not blocked;
  // until the extra accounts are renamed or removed, a username/email that exists twice matches
  // both accounts and login picks one of them. Re-running this migration's SQL later adds the index.
  if (names.length) {
    console.warn(`[migration 20240111] ${names.length} username(s) differ only by letter case; skipping users_user_name_lower_unique: ${names.map((r) => r.key).join(', ')}`);
  } else {
    await knex.raw('CREATE UNIQUE INDEX IF NOT EXISTS users_user_name_lower_unique ON users (LOWER(user_name))');
  }
  if (emails.length) {
    console.warn(`[migration 20240111] ${emails.length} email(s) differ only by letter case; skipping users_email_lower_unique`);
  } else {
    await knex.raw('CREATE UNIQUE INDEX IF NOT EXISTS users_email_lower_unique ON users (LOWER(email)) WHERE email IS NOT NULL');
  }
}

export async function down(knex: Knex): Promise<void> {
  await knex.raw('DROP INDEX IF EXISTS users_email_lower_unique');
  await knex.raw('DROP INDEX IF EXISTS users_user_name_lower_unique');
}
