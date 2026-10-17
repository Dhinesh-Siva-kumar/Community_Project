import 'dotenv/config';
import db from '../src/config/db';
import { logAudit } from '../src/services/audit.service';

/**
 * One-time setup of the official worldwide "Tamilya" community.
 *
 * Run with: npm run create:tamilya-community [-- [--admin=<admin email>] [--repair]]
 *
 * - Owned by an ADMIN (--admin=<email>, else the oldest ADMIN user).
 * - is_default + is_global, so every newly registered user is auto-joined by
 *   autoJoinDefaultCommunities() in auth.service.ts — no extra code needed.
 * - is_readonly, so only admins can post/like/comment and nobody can leave.
 * - No category, no country, no private scoping.
 * - Enrols every existing user.
 *
 * Idempotent, so it runs on every deploy (scripts/deploy.sh): if a community
 * named "Tamilya" already exists it is left untouched — admin edits made in
 * the console (description, rules, tabs, ...) are never overwritten — and
 * only users not yet enrolled are added. Pass --repair to re-apply the
 * official flags/settings below to the existing community.
 */

const COMMUNITY_NAME = 'Tamilya';
const COMMUNITY_DESCRIPTION = 'The official worldwide Tamilya community.';

const REPAIR = process.argv.slice(2).includes('--repair');

function getAdminEmailArg(): string | undefined {
  const arg = process.argv.slice(2).find((a) => a.startsWith('--admin='));
  return arg ? arg.slice('--admin='.length).trim() || undefined : undefined;
}

async function main(): Promise<void> {
  const adminEmail = getAdminEmailArg();

  const adminQuery = db('users').where({ role: 'ADMIN' });
  if (adminEmail) adminQuery.andWhere({ email: adminEmail });
  const admin = await adminQuery.orderBy('created_at', 'asc').select('id', 'email').first() as
    { id: string; email: string | null } | undefined;
  if (!admin) {
    throw new Error(adminEmail ? `No ADMIN user found with email ${adminEmail}` : 'No ADMIN user found — run the seed first');
  }

  const fields = {
    description: COMMUNITY_DESCRIPTION,
    status: 'APPROVED',
    is_active: true,
    is_default: true,
    is_global: true,
    is_private: false,
    is_readonly: true,
    community_type: 'INDIVIDUAL',
    interest_id: null,
    interest_ids: db.raw("'{}'::integer[]"),
    country: null,
    country_id: null,
    state_id: null,
    city_id: null,
    community_modes: ['HELP', 'EMERGENCY', 'ENQUIRE'],
  };

  const { communityId, created, enrolled } = await db.transaction(async (trx) => {
    const existing = await trx('communities').where({ name: COMMUNITY_NAME }).select('id').first() as { id: string } | undefined;

    let id: string;
    if (existing) {
      id = existing.id;
      if (REPAIR) await trx('communities').where({ id }).update(fields);
    } else {
      const [row] = await trx('communities')
        .insert({ name: COMMUNITY_NAME, created_by_id: admin.id, ...fields })
        .returning('id');
      id = (row as { id: string }).id;
    }

    const result = await trx.raw(
      `INSERT INTO community_members (user_id, community_id)
       SELECT id, ? FROM users
       ON CONFLICT (user_id, community_id) DO NOTHING`,
      [id],
    );

    return { communityId: id, created: !existing, enrolled: Number(result.rowCount ?? 0) };
  });

  // Only audit real changes — a routine deploy run that found nothing to do
  // shouldn't add a log row every time.
  if (created || REPAIR || enrolled > 0) {
    await logAudit(
      admin.id,
      created ? 'COMMUNITY_CREATED' : 'COMMUNITY_UPDATED',
      { name: COMMUNITY_NAME, script: 'create-tamilya-community', enrolled, repair: REPAIR },
      'communities',
      communityId,
    );
  }

  const [{ total }] = await db('community_members').where({ community_id: communityId }).count({ total: '*' });
  console.log(
    `${created ? 'Created' : REPAIR ? 'Repaired existing' : 'Found existing (left unchanged)'} "${COMMUNITY_NAME}" community (${communityId}), ` +
    `owner ${admin.email ?? admin.id}. Enrolled ${enrolled} new member(s); ${total} member(s) total.`,
  );
}

main()
  .then(() => db.destroy())
  .then(() => process.exit(0))
  .catch(async (err) => {
    console.error('Tamilya community setup failed:', err);
    await db.destroy().catch(() => undefined);
    process.exit(1);
  });
