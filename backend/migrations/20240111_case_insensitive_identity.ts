import { Knex } from 'knex';

/**
 * Usernames and emails become unique case-insensitively ("Jeevitha" and
 * "jeevitha" are the same account). The app now looks both up with
 * LOWER(...) = LOWER(?) (common/user-lookup.ts); these indexes enforce it and
 * keep those lookups fast.
 *
 * Existing case-variant duplicates are NOT renamed automatically — that would
 * silently change someone's login. If any exist, this migration stops and lists
 * them; rename or remove the extra accounts (admin console), then re-run
 * `npm run migrate`.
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
  if (names.length || emails.length) {
    const lines: string[] = [];
    for (const r of names) lines.push(`  username "${r.key}": ${JSON.stringify(r.accounts)}`);
    for (const r of emails) lines.push(`  email "${r.key}": ${JSON.stringify(r.accounts)}`);
    throw new Error(
      'Cannot make usernames/emails case-insensitive: these accounts differ only by letter case.\n' +
      lines.join('\n') +
      '\nRename or remove the extra accounts, then run the migration again.',
    );
  }

  await knex.raw('CREATE UNIQUE INDEX IF NOT EXISTS users_user_name_lower_unique ON users (LOWER(user_name))');
  await knex.raw('CREATE UNIQUE INDEX IF NOT EXISTS users_email_lower_unique ON users (LOWER(email)) WHERE email IS NOT NULL');
}

export async function down(knex: Knex): Promise<void> {
  await knex.raw('DROP INDEX IF EXISTS users_email_lower_unique');
  await knex.raw('DROP INDEX IF EXISTS users_user_name_lower_unique');
}
