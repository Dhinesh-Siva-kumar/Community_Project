import 'dotenv/config';
import { z } from 'zod';
import db from '../src/config/db';
import { deleteUserPermanently } from '../src/modules/users/users.service';

/**
 * Permanently (hard) deletes ONE user and everything that cascades from them.
 *
 * Run with: npm run delete:user -- <userId> [--confirm]
 *
 * Without --confirm it is a dry run: prints the user and how many rows would
 * be removed from every table that references users, then exits untouched.
 * All FKs to users are ON DELETE CASCADE (or SET NULL), so content the user
 * created (posts, communities, businesses, events, jobs, ...) is deleted too.
 * audit_logs has no FK and is intentionally kept as an audit trail.
 * Admin accounts are refused. The deletion itself is shared with the in-app
 * "Delete account" endpoint (usersService.deleteUserPermanently).
 */

interface FkRef { table: string; column: string; deleteRule: string }

async function findUserFks(): Promise<FkRef[]> {
  const { rows } = await db.raw(`
    SELECT kcu.table_name AS "table", kcu.column_name AS "column", rc.delete_rule AS "deleteRule"
    FROM information_schema.referential_constraints rc
    JOIN information_schema.key_column_usage kcu
      ON kcu.constraint_name = rc.constraint_name AND kcu.constraint_schema = rc.constraint_schema
    JOIN information_schema.constraint_column_usage ccu
      ON ccu.constraint_name = rc.unique_constraint_name AND ccu.constraint_schema = rc.unique_constraint_schema
    WHERE ccu.table_name = 'users' AND ccu.column_name = 'id' AND kcu.table_name <> 'users'
    ORDER BY kcu.table_name, kcu.column_name
  `);
  return rows as FkRef[];
}

async function main(): Promise<void> {
  const userId = z.string().uuid('First argument must be a user UUID').parse(process.argv[2]);
  const confirm = process.argv.includes('--confirm');

  const user = await db('users').where({ id: userId }).first();
  if (!user) throw new Error(`User ${userId} not found`);
  if (user.role === 'ADMIN' || user.role === 'SUPER_ADMIN') throw new Error('Refusing to delete an admin account');

  console.log('User:', {
    id: user.id, email: user.email, userName: user.user_name,
    phoneNo: user.phone_no, country: user.country, isBlocked: user.is_blocked,
  });

  const fks = await findUserFks();
  console.log('\nRows that will be removed/updated:');
  for (const fk of fks) {
    const [{ count }] = await db(fk.table).where(fk.column, userId).count({ count: '*' });
    if (Number(count) > 0) console.log(`  ${fk.table}.${fk.column} (${fk.deleteRule}): ${count}`);
  }

  const owned = await db('communities').where({ created_by_id: userId }).select('id', 'name');
  for (const c of owned) {
    const [{ members }] = await db('community_members').where({ community_id: c.id }).count({ members: '*' });
    const [{ posts }] = await db('posts').where({ community_id: c.id }).count({ posts: '*' });
    console.log(`  owned community "${c.name}": ${members} members, ${posts} posts (all deleted)`);
  }

  if (!confirm) {
    console.log('\nDry run only. Re-run with --confirm to delete permanently.');
    return;
  }

  await deleteUserPermanently(userId);
  console.log('\nUser, dependent rows and uploaded files (best effort) deleted.');
}

main()
  .catch((err) => {
    console.error(err instanceof Error ? err.message : err);
    process.exitCode = 1;
  })
  .finally(() => db.destroy());
