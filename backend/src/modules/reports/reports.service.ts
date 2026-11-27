import { Knex } from 'knex';
import db from '../../config/db';
import { AppError } from '../../middleware/errorHandler';
import { logAudit } from '../../services/audit.service';
import * as usersService from '../users/users.service';
import { CreateReportDtoType, AdminListReportsQueryDtoType, AdminResolveReportDtoType } from './reports.dto';
import { escapeLike } from '../../common/like';

const TARGET_TABLE: Record<CreateReportDtoType['targetType'], string> = {
  USER: 'users',
  POST: 'posts',
  BUSINESS: 'businesses',
  JOB: 'jobs',
  COMMUNITY: 'communities',
  EVENT: 'events',
  REEL: 'reels',
  REEL_COMMENT: 'reel_comments',
  CHAT_MESSAGE: 'chat_messages',
  COMMUNITY_CHAT_MESSAGE: 'community_chat_messages',
};

// Reels and their comments are soft-deleted, so "exists" has to mean "not deleted".
const SOFT_DELETED_TARGETS = new Set<string>(['REEL', 'REEL_COMMENT', 'CHAT_MESSAGE', 'COMMUNITY_CHAT_MESSAGE']);

export async function createReport(reporterId: string, dto: CreateReportDtoType) {
  const table = TARGET_TABLE[dto.targetType];
  const target = await db(table)
    .where({ id: dto.targetId })
    .modify((qb) => {
      if (SOFT_DELETED_TARGETS.has(dto.targetType)) qb.whereNull('deleted_at');
    })
    .first();
  if (!target) throw new AppError(404, `${dto.targetType} not found`, 'REPORT_TARGET_NOT_FOUND');

  // Private messages can only be reported by the person they were sent to (never by outsiders or the sender).
  if (dto.targetType === 'CHAT_MESSAGE') {
    const m = target as { conversation_id: string; sender_id: string };
    const conv = await db('chat_conversations').where({ id: m.conversation_id }).first() as
      { user_a_id: string; user_b_id: string } | undefined;
    const inConversation = !!conv && (conv.user_a_id === reporterId || conv.user_b_id === reporterId);
    if (!inConversation || m.sender_id === reporterId) {
      throw new AppError(404, `${dto.targetType} not found`, 'REPORT_TARGET_NOT_FOUND');
    }
  }

  // Group chat messages can be reported by any other member of that community's chat.
  if (dto.targetType === 'COMMUNITY_CHAT_MESSAGE') {
    const m = target as { community_id: string; sender_id: string };
    const member = m.sender_id !== reporterId
      && await db('community_members').where({ community_id: m.community_id, user_id: reporterId }).first('id');
    if (!member) throw new AppError(404, `${dto.targetType} not found`, 'REPORT_TARGET_NOT_FOUND');
  }

  const existing = await db('reports')
    .where({ target_type: dto.targetType, target_id: dto.targetId, reporter_id: reporterId, status: 'PENDING' })
    .first();
  if (existing) throw new AppError(409, 'You have already reported this', 'ALREADY_REPORTED');

  const [report] = await db('reports')
    .insert({
      reporter_id: reporterId,
      target_type: dto.targetType,
      target_id: dto.targetId,
      reason: dto.reason,
      details: dto.details ?? null,
    })
    .returning('*');

  await logAudit(reporterId, 'REPORT_FILED', { targetType: dto.targetType, reason: dto.reason }, 'reports', report.id);

  return report;
}

export async function countPending() {
  const [{ total }] = await db('reports').where({ status: 'PENDING' }).count({ total: '*' });
  return { count: Number(total) };
}

async function resolveTargetLabel(targetType: string, targetId: string): Promise<string | null> {
  switch (targetType) {
    case 'USER': {
      const row = await db('users').where({ id: targetId }).first('display_name', 'user_name');
      return row ? (row.display_name ?? row.user_name ?? null) : null;
    }
    case 'POST': {
      const row = await db('posts').where({ id: targetId }).first('content');
      return row ? String(row.content ?? '').slice(0, 80) : null;
    }
    case 'BUSINESS':
    case 'COMMUNITY': {
      const row = await db(TARGET_TABLE[targetType as keyof typeof TARGET_TABLE]).where({ id: targetId }).first('name');
      return row ? (row.name ?? null) : null;
    }
    case 'JOB':
    case 'EVENT': {
      const row = await db(TARGET_TABLE[targetType as keyof typeof TARGET_TABLE]).where({ id: targetId }).first('title');
      return row ? (row.title ?? null) : null;
    }
    case 'REEL': {
      const row = await db('reels as r').join('users as u', 'r.user_id', 'u.id').where('r.id', targetId)
        .first('r.caption', 'u.display_name', 'u.user_name');
      if (!row) return null;
      const caption = String(row.caption ?? '').slice(0, 80);
      return caption || `Reel by ${row.display_name ?? row.user_name ?? 'a member'}`;
    }
    case 'CHAT_MESSAGE':
    case 'COMMUNITY_CHAT_MESSAGE': {
      const row = await db(TARGET_TABLE[targetType as keyof typeof TARGET_TABLE]).where({ id: targetId }).first('body', 'attachment_type', 'attachment_name');
      if (!row) return null;
      const body = String(row.body ?? '').slice(0, 80);
      if (body) return body;
      // An attachment-only message would otherwise show an empty label to admins.
      return row.attachment_type ? `[${row.attachment_type}] ${String(row.attachment_name ?? '').slice(0, 60)}`.trim() : '';
    }
    case 'REEL_COMMENT': {
      const row = await db('reel_comments').where({ id: targetId }).first('content');
      return row ? String(row.content ?? '').slice(0, 80) : null;
    }
    default:
      return null;
  }
}

export async function adminListReports(query: AdminListReportsQueryDtoType) {
  const { page, limit, status, targetType, targetId, reason, search } = query;
  const offset = (page - 1) * limit;

  const applyFilters = (qb: Knex.QueryBuilder) => {
    if (status) qb.where('r.status', status);
    if (targetType) qb.where('r.target_type', targetType);
    if (targetId) qb.where('r.target_id', targetId);
    if (reason) qb.where('r.reason', reason);
    if (search) {
      const term = `%${escapeLike(search)}%`;
      qb.where((b) => {
        b.whereILike('ru.display_name', term).orWhereILike('ru.user_name', term);
      });
    }
  };

  const baseQuery = () => db('reports as r').join('users as ru', 'r.reporter_id', 'ru.id');

  const dataQuery = baseQuery()
    .leftJoin('users as au', 'r.resolved_by', 'au.id')
    .select(
      'r.*',
      'ru.display_name as reporter_display_name', 'ru.user_name as reporter_user_name',
      'au.display_name as resolved_by_name',
    )
    .orderBy('r.created_at', 'desc')
    .limit(limit)
    .offset(offset);
  const countQuery = baseQuery().count({ total: '*' });
  applyFilters(dataQuery);
  applyFilters(countQuery);

  const [rows, countRows] = await Promise.all([dataQuery, countQuery]);
  const total = Number((countRows[0] as { total: string | number })?.total ?? 0);

  const data = await Promise.all((rows as Array<Record<string, unknown>>).map(async (r) => ({
    id: r['id'],
    targetType: r['target_type'],
    targetId: r['target_id'],
    targetLabel: await resolveTargetLabel(r['target_type'] as string, r['target_id'] as string),
    reason: r['reason'],
    details: r['details'],
    status: r['status'],
    createdAt: r['created_at'],
    resolvedAt: r['resolved_at'],
    resolvedByName: r['resolved_by_name'],
    adminNote: r['admin_note'],
    reporter: {
      id: r['reporter_id'],
      displayName: r['reporter_display_name'],
      userName: r['reporter_user_name'],
    },
  })));

  return { data, pagination: { page, limit, total, totalPages: Math.ceil(total / limit) || 1 } };
}

/**
 * Auto-resolves every PENDING report against a target once an admin has
 * already acted on it directly (hide/remove) — a report shouldn't stay
 * open on a reel that's already been dealt with.
 */
export async function resolvePendingReportsForTarget(
  targetType: CreateReportDtoType['targetType'],
  targetId: string,
  adminId: string,
  note: string,
): Promise<void> {
  const pending = await db('reports').where({ target_type: targetType, target_id: targetId, status: 'PENDING' }).select('id');
  if (!pending.length) return;
  await db('reports')
    .where({ target_type: targetType, target_id: targetId, status: 'PENDING' })
    .update({ status: 'REVIEWED', admin_note: note, resolved_by: adminId, resolved_at: db.fn.now(), updated_at: db.fn.now() });
  for (const { id } of pending as Array<{ id: string }>) {
    await logAudit(adminId, 'REPORT_REVIEWED', { adminNote: note, autoResolved: true }, 'reports', id);
  }
}

export async function adminResolveReport(reportId: string, adminId: string, dto: AdminResolveReportDtoType, callerRole?: string) {
  const report = await db('reports').where({ id: reportId }).first() as Record<string, unknown> | undefined;
  if (!report) throw new AppError(404, 'Report not found', 'REPORT_NOT_FOUND');

  // Block first: blockUser refuses admin targets, and a refused block must not leave the report marked resolved.
  if (dto.blockTarget && report['target_type'] === 'USER') {
    await usersService.blockUser(report['target_id'] as string, adminId, callerRole);
  }

  await db('reports').where({ id: reportId }).update({
    status: dto.status,
    admin_note: dto.adminNote || null,
    resolved_by: adminId,
    resolved_at: db.fn.now(),
    updated_at: db.fn.now(),
  });

  await logAudit(
    adminId,
    dto.status === 'REVIEWED' ? 'REPORT_REVIEWED' : 'REPORT_DISMISSED',
    { adminNote: dto.adminNote, blockedTarget: dto.blockTarget },
    'reports',
    reportId,
  );

  return { message: 'Report updated' };
}
