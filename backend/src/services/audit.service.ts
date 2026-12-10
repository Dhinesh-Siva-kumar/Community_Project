import db from '../config/db';
import { getRequestContext } from './request-context';
import { escapeLike } from '../common/like';

export type AuditAction =
  // Auth
  | 'USER_REGISTER'
  | 'USER_LOGIN'
  | 'USER_LOGOUT'
  | 'PASSWORD_RESET'
  | 'PASSWORD_CHANGED'
  // Users (admin)
  | 'PROFILE_UPDATE'
  | 'USER_BLOCKED'
  | 'USER_UNBLOCKED'
  | 'USER_CREATED'
  | 'USER_DELETED'
  | 'ACCOUNT_SELF_DELETED'
  | 'ROLE_CHANGED'
  | 'TRUST_GRANTED'
  | 'TRUST_REVOKED'
  | 'NOTIFICATION_SENT'
  // Posts
  | 'POST_CREATED'
  | 'POST_UPDATED'
  | 'POST_DELETED'
  | 'POST_APPROVED'
  | 'POST_REJECTED'
  | 'POST_NEEDS_INFO'
  | 'COMMENT_ADDED'
  | 'COMMENT_DELETED'
  // Communities
  | 'COMMUNITY_CREATED'
  | 'COMMUNITY_UPDATED'
  | 'COMMUNITY_DELETED'
  | 'COMMUNITY_JOINED'
  | 'COMMUNITY_LEFT'
  | 'COMMUNITY_APPROVED'
  | 'COMMUNITY_REJECTED'
  | 'COMMUNITY_NEEDS_INFO'
  // Business
  | 'BUSINESS_CATEGORY_CREATED'
  | 'BUSINESS_CATEGORY_UPDATED'
  | 'BUSINESS_CATEGORY_DELETED'
  | 'BUSINESS_CREATED'
  | 'BUSINESS_UPDATED'
  | 'BUSINESS_DELETED'
  | 'BUSINESS_APPROVED'
  | 'BUSINESS_REJECTED'
  | 'BUSINESS_NEEDS_INFO'
  // Events
  | 'EVENT_CREATED'
  | 'EVENT_UPDATED'
  | 'EVENT_DELETED'
  | 'EVENT_APPROVED'
  | 'EVENT_REJECTED'
  | 'EVENT_NEEDS_INFO'
  // Jobs
  | 'JOB_CREATED'
  | 'JOB_UPDATED'
  | 'JOB_DELETED'
  | 'JOB_APPROVED'
  | 'JOB_REJECTED'
  | 'JOB_NEEDS_INFO'
  // Reports (generic)
  | 'REPORT_FILED'
  | 'REPORT_REVIEWED'
  | 'REPORT_DISMISSED'
  // Student Connect & Mentor
  | 'STUDENT_PROFILE_REGISTERED'
  | 'STUDENT_PROFILE_UPDATED'
  | 'STUDENT_CONNECTION_REQUEST_SENT'
  | 'STUDENT_CONNECTION_ACCEPTED'
  | 'STUDENT_CONNECTION_DECLINED'
  | 'STUDENT_SAVED_TOGGLED'
  | 'STUDENT_REPORT_FILED'
  | 'STUDENT_USER_BLOCKED'
  | 'STUDENT_VERIFICATION_APPROVED'
  | 'STUDENT_VERIFICATION_REJECTED'
  | 'STUDENT_VERIFICATION_REVOKED'
  | 'STUDENT_PROFILE_ACTIVATED'
  | 'STUDENT_PROFILE_DEACTIVATED'
  | 'STUDENT_REPORT_REVIEWED'
  | 'STUDENT_REPORT_DISMISSED'
  | 'MASTER_UNIVERSITY_CREATED'
  | 'MASTER_UNIVERSITY_UPDATED'
  | 'MASTER_UNIVERSITY_DELETED'
  | 'MASTER_COURSE_CREATED'
  | 'MASTER_COURSE_UPDATED'
  | 'MASTER_COURSE_DELETED'
  | 'STUDENT_CHAT_MESSAGE_SENT'
  | 'STUDENT_CHAT_THREAD_VIEWED_BY_ADMIN'
  | 'STUDENT_DOCUMENT_VIEWED_BY_ADMIN'
  | string;

export async function logAudit(
  userId: string | null,
  action: AuditAction,
  metadata?: Record<string, unknown>,
  resource?: string,
  resourceId?: string,
): Promise<void> {
  try {
    const ctx = getRequestContext();
    await db('audit_logs').insert({
      user_id:     userId,
      action,
      resource:    resource    ?? null,
      resource_id: resourceId  ?? null,
      metadata:    metadata ? JSON.stringify(metadata) : null,
      ip_address:  ctx?.ipAddress ?? null,
      user_agent:  ctx?.userAgent ?? null,
    });
  } catch (err) {
    console.error('[AuditService] Failed to write audit log:', err);
  }
}

// ---------------------------------------------------------------------------
// Read side — shared by the admin Audit Log page (modules/audit) and the
// per-user activity drawer (modules/users), so query logic lives in one place.
// ---------------------------------------------------------------------------
export interface AuditLogFilters {
  page: number;
  limit: number;
  action?: string;
  resource?: string;
  /** Who performed the action (audit_logs.user_id). */
  actorId?: string;
  /** Per-user drawer filter: actions recorded against this user as the target. */
  targetUserId?: string;
  /**
   * Inclusive range. Either a full ISO instant (the web client sends the
   * admin's local-day bounds) or a bare YYYY-MM-DD, read as a UTC day.
   */
  dateFrom?: string;
  dateTo?: string;
  /** Free-text search over action, resource, target id, metadata and actor. */
  q?: string;
  /** 'admin' = only actions by ADMIN/SUPER_ADMIN accounts, sign-in/out excluded. */
  scope?: 'all' | 'admin';
}

/** Sign-in/out rows are noise in an "admin actions" view. */
const SESSION_ACTIONS = ['USER_LOGIN', 'USER_LOGOUT'];

function rangeBound(value: string, edge: 'start' | 'end'): string {
  if (/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    return edge === 'start' ? `${value}T00:00:00.000Z` : `${value}T23:59:59.999Z`;
  }
  return new Date(value).toISOString();
}

/**
 * Applied identically to the page query and the count query, so the total
 * always matches the rows the filters can return. Every column is qualified:
 * users also has created_at, which made the old unqualified date filter fail.
 */
function applyAuditFilters(q: ReturnType<typeof db>, f: AuditLogFilters): void {
  if (f.action) q.where('al.action', f.action);
  if (f.resource) q.where('al.resource', f.resource);
  if (f.actorId) q.where('al.user_id', f.actorId);
  if (f.targetUserId) q.where({ 'al.resource': 'users', 'al.resource_id': f.targetUserId });
  if (f.dateFrom) q.where('al.created_at', '>=', rangeBound(f.dateFrom, 'start'));
  if (f.dateTo) q.where('al.created_at', '<=', rangeBound(f.dateTo, 'end'));
  if (f.scope === 'admin') {
    q.whereIn('u.role', ['ADMIN', 'SUPER_ADMIN']).whereNotIn('al.action', SESSION_ACTIONS);
  }
  if (f.q && f.q.trim()) {
    const term = `%${escapeLike(f.q.trim())}%`;
    q.where((b) => {
      b.whereILike('al.action', term)
        .orWhereILike('al.resource', term)
        .orWhereILike('al.resource_id', term)
        .orWhereILike('al.metadata', term)
        .orWhereILike('al.ip_address', term)
        .orWhereILike('u.user_name', term)
        .orWhereILike('u.display_name', term);
    });
  }
}

function auditBaseQuery() {
  return db('audit_logs as al').leftJoin('users as u', 'al.user_id', 'u.id');
}

function mapAuditRow(l: any) {
  return {
    id:            l.id,
    action:        l.action,
    resource:      l.resource,
    resourceId:    l.resource_id,
    metadata:      l.metadata ? (() => { try { return JSON.parse(l.metadata); } catch { return l.metadata; } })() : null,
    // ISO-8601 UTC; clients render it in the viewer's timezone and label it.
    createdAt:     l.created_at instanceof Date ? l.created_at.toISOString() : new Date(l.created_at).toISOString(),
    ipAddress:     l.ip_address ?? null,
    userAgent:     l.user_agent ?? null,
    actor: l.actor_id ? {
      id:          l.actor_id,
      displayName: l.actor_name,
      userName:    l.actor_username,
      avatar:      l.actor_avatar,
      role:        l.actor_role,
    } : null,
  };
}

const AUDIT_COLUMNS = [
  'al.id', 'al.action', 'al.resource', 'al.resource_id',
  'al.metadata', 'al.created_at', 'al.ip_address', 'al.user_agent',
  'u.id as actor_id', 'u.display_name as actor_name',
  'u.user_name as actor_username', 'u.avatar as actor_avatar', 'u.role as actor_role',
];

export async function listAuditLogs(filters: AuditLogFilters) {
  const { page, limit } = filters;
  const offset = (page - 1) * limit;

  const query = auditBaseQuery().select(AUDIT_COLUMNS).orderBy([{ column: 'al.created_at', order: 'desc' }, { column: 'al.id', order: 'desc' }]);
  applyAuditFilters(query, filters);

  const countQuery = auditBaseQuery();
  applyAuditFilters(countQuery, filters);

  const [logs, [{ total }]] = await Promise.all([
    query.limit(limit).offset(offset),
    countQuery.count({ total: '*' }),
  ]);

  return {
    data:       (logs as any[]).map(mapAuditRow),
    total:      Number(total),
    page,
    limit,
    totalPages: Math.ceil(Number(total) / limit),
  };
}

/** Hard ceiling for one export so a huge log can't exhaust memory. */
export const AUDIT_EXPORT_MAX_ROWS = 50_000;

/** All rows matching the filters (newest first, capped), for CSV export. */
export async function listAuditLogsForExport(filters: Omit<AuditLogFilters, 'page' | 'limit'>) {
  const query = auditBaseQuery().select(AUDIT_COLUMNS).orderBy('al.created_at', 'desc').limit(AUDIT_EXPORT_MAX_ROWS);
  applyAuditFilters(query, { ...filters, page: 1, limit: AUDIT_EXPORT_MAX_ROWS });
  return (await query as any[]).map(mapAuditRow);
}

/** Distinct action/resource values and actors seen so far, for admin filter dropdowns. */
export async function getAuditLogFacets() {
  const [actions, resources, actors] = await Promise.all([
    db('audit_logs').distinct('action').orderBy('action') as Promise<{ action: string }[]>,
    db('audit_logs').distinct('resource').whereNotNull('resource').orderBy('resource') as Promise<{ resource: string }[]>,
    db('audit_logs as al')
      .join('users as u', 'al.user_id', 'u.id')
      .distinct('u.id', 'u.display_name', 'u.user_name', 'u.avatar', 'u.role')
      .orderBy('u.display_name') as Promise<{ id: string; display_name: string; user_name: string; avatar: string | null; role: string }[]>,
  ]);
  return {
    actions:   actions.map((a) => a.action),
    resources: resources.map((r) => r.resource),
    actors:    actors.map((a) => ({
      id: a.id, displayName: a.display_name, userName: a.user_name, avatar: a.avatar, role: a.role,
    })),
  };
}
