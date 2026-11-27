import 'dotenv/config';
import db from '../src/config/db';
import { logAudit } from '../src/services/audit.service';

/**
 * Setup of the official worldwide "Tamilya" community.
 *
 * Run with: npm run create:tamilya-community [-- [--admin=<admin email>] [--repair]]
 *
 * - Owned by an ADMIN (--admin=<email>, else the oldest ADMIN user).
 * - is_default + is_global, so every newly registered user is auto-joined by
 *   autoJoinDefaultCommunities() in auth.service.ts — no extra code needed.
 * - is_readonly, so only admins can post/like/comment and nobody can leave.
 * - No category, no country, no private scoping.
 * - Enrolls every existing user.
 *
 * A MANUAL, one-time task: scripts/deploy.sh does NOT run it. Run it by hand
 * only on a fresh install, or to enrol users missing from the community.
 * It is idempotent, so an accidental extra run changes nothing. The existing
 * community is recognised by its FLAGS (is_readonly + is_default + is_global),
 * never by its name, because admins are free to rename it — matching on the
 * name created a second community once the original was renamed. The name is
 * only a fallback for a community whose flags were switched off. An existing
 * community is left untouched (admin edits to the name, description, rules,
 * tabs, ... are never overwritten) and only users not yet enrolled are added.
 * Pass --repair to re-apply the official flags/settings below to it (the name
 * is never reset).
 *
 * If more than one flagged community exists the oldest is used and the others
 * are reported in a warning; nothing is ever deleted by this script.
 */

export const COMMUNITY_NAME = 'Tamilya';
const COMMUNITY_DESCRIPTION = 'The official worldwide Tamilya community.';

export interface EnsureOptions {
  /** Owner for a newly created community: this ADMIN's email, else the oldest ADMIN. */
  adminEmail?: string;
  /** Re-apply the official flags/settings to the existing community. */
  repair?: boolean;
}

export interface EnsureResult {
  communityId: string;
  /** Current name of the chosen community (may differ from COMMUNITY_NAME). */
  name: string;
  created: boolean;
  matchedBy: 'flags' | 'name' | 'created';
  enrolled: number;
  totalMembers: number;
  /** Other communities that also carry the official flags (reported, never touched). */
  duplicateIds: string[];
  ownerLabel: string;
}

export async function ensureTamilyaCommunity(options: EnsureOptions = {}): Promise<EnsureResult> {
  const repair = options.repair === true;

  const adminQuery = db('users').where({ role: 'ADMIN' });
  if (options.adminEmail) adminQuery.andWhereRaw('LOWER(email) = LOWER(?)', [options.adminEmail.trim()]);
  const admin = await adminQuery.orderBy('created_at', 'asc').select('id', 'email').first() as
    { id: string; email: string | null } | undefined;
  if (!admin) {
    throw new Error(options.adminEmail ? `No ADMIN user found with email ${options.adminEmail}` : 'No ADMIN user found — run the seed first');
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

  const outcome = await db.transaction(async (trx) => {
    // 1) By flags (oldest first): survives any rename of the community.
    const flagged = await trx('communities')
      .where({ is_readonly: true, is_default: true, is_global: true })
      .orderBy('created_at', 'asc')
      .select('id', 'name') as Array<{ id: string; name: string }>;

    let id: string;
    let name: string;
    let matchedBy: EnsureResult['matchedBy'];
    let duplicateIds: string[] = [];

    if (flagged.length > 0) {
      ({ id, name } = flagged[0]);
      matchedBy = 'flags';
      duplicateIds = flagged.slice(1).map((c) => c.id);
    } else {
      // 2) Fallback: a community that still has the official name but lost its flags.
      const byName = await trx('communities').where({ name: COMMUNITY_NAME }).orderBy('created_at', 'asc').select('id', 'name').first() as
        { id: string; name: string } | undefined;
      if (byName) {
        ({ id, name } = byName);
        matchedBy = 'name';
      } else {
        // 3) Nothing matches: create it.
        const [row] = await trx('communities')
          .insert({ name: COMMUNITY_NAME, created_by_id: admin.id, ...fields })
          .returning('id');
        id = (row as { id: string }).id;
        name = COMMUNITY_NAME;
        matchedBy = 'created';
      }
    }

    if (matchedBy !== 'created' && repair) await trx('communities').where({ id }).update(fields);

    const result = await trx.raw(
      `INSERT INTO community_members (user_id, community_id)
       SELECT id, ? FROM users
       ON CONFLICT (user_id, community_id) DO NOTHING`,
      [id],
    );

    return { id, name, matchedBy, duplicateIds, enrolled: Number(result.rowCount ?? 0) };
  });

  const created = outcome.matchedBy === 'created';

  // Only audit real changes — a routine deploy run that found nothing to do
  // shouldn't add a log row every time.
  if (created || repair || outcome.enrolled > 0) {
    await logAudit(
      admin.id,
      created ? 'COMMUNITY_CREATED' : 'COMMUNITY_UPDATED',
      { name: outcome.name, script: 'create-tamilya-community', enrolled: outcome.enrolled, repair, matchedBy: outcome.matchedBy },
      'communities',
      outcome.id,
    );
  }

  const [{ total }] = await db('community_members').where({ community_id: outcome.id }).count({ total: '*' });

  return {
    communityId: outcome.id,
    name: outcome.name,
    created,
    matchedBy: outcome.matchedBy,
    enrolled: outcome.enrolled,
    totalMembers: Number(total),
    duplicateIds: outcome.duplicateIds,
    ownerLabel: admin.email ?? admin.id,
  };
}

function getAdminEmailArg(argv: string[]): string | undefined {
  const arg = argv.find((a) => a.startsWith('--admin='));
  return arg ? arg.slice('--admin='.length).trim() || undefined : undefined;
}

async function runCli(): Promise<void> {
  const argv = process.argv.slice(2);
  const result = await ensureTamilyaCommunity({ adminEmail: getAdminEmailArg(argv), repair: argv.includes('--repair') });

  const verb = result.created ? 'Created' : argv.includes('--repair') ? 'Repaired existing' : 'Found existing (left unchanged)';
  console.log(
    `${verb} official community "${result.name}" (${result.communityId}, matched by ${result.matchedBy}), ` +
    `owner ${result.ownerLabel}. Enrolled ${result.enrolled} new member(s); ${result.totalMembers} member(s) total.`,
  );
  if (result.duplicateIds.length > 0) {
    console.warn(
      `WARNING: ${result.duplicateIds.length} other community(ies) also carry the official flags ` +
      `(is_readonly + is_default + is_global): ${result.duplicateIds.join(', ')}. ` +
      `Used the oldest one; nothing was deleted. Remove the extra one(s) manually.`,
    );
  }
}

if (require.main === module) {
  runCli()
    .then(() => db.destroy())
    .then(() => process.exit(0))
    .catch(async (err) => {
      console.error('Tamilya community setup failed:', err);
      await db.destroy().catch(() => undefined);
      process.exit(1);
    });
}
