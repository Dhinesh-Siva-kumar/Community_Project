import {
  listAuditLogs, listAuditLogsForExport, getAuditLogFacets, logAudit, AuditLogFilters,
} from '../../services/audit.service';
import { toCsv } from '../../common/csv';
import type { AuditLogQueryDtoType, AuditLogExportQueryDtoType } from './audit.dto';

export async function getAuditLogs(query: AuditLogQueryDtoType) {
  const filters: AuditLogFilters = { ...query };
  return listAuditLogs(filters);
}

export async function getFacets() {
  return getAuditLogFacets();
}

/** CSV of every row matching the filters. The export itself is audited. */
export async function exportAuditLogs(actorId: string, query: AuditLogExportQueryDtoType) {
  const rows = await listAuditLogsForExport(query);
  const csv = toCsv(
    ['Time (UTC)', 'Action', 'Actor', 'Actor username', 'Actor role', 'Resource', 'Resource ID', 'IP address', 'Device', 'Details'],
    rows.map((r) => [
      r.createdAt, r.action, r.actor?.displayName ?? '', r.actor?.userName ?? '', r.actor?.role ?? '',
      r.resource ?? '', r.resourceId ?? '', r.ipAddress ?? '', r.userAgent ?? '',
      r.metadata == null ? '' : typeof r.metadata === 'string' ? r.metadata : JSON.stringify(r.metadata),
    ]),
  );
  await logAudit(actorId, 'AUDIT_EXPORTED', { rows: rows.length, filters: query }, 'audit_logs');
  return csv;
}
