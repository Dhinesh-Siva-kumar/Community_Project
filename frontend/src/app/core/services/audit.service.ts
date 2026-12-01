import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { ApiService } from './api.service';
import { AuditLogResponse } from '../models';

export interface AuditLogFilterParams {
  page?:     number;
  limit?:    number;
  action?:   string;
  resource?: string;
  /** Actor id — who performed the action. */
  actorId?:  string;
  /** ISO instants (the admin's local-day bounds) or YYYY-MM-DD. */
  dateFrom?: string;
  dateTo?:   string;
  /** Free-text search (action, resource, target id, details, IP, actor). */
  q?:        string;
  /** 'admin' = actions by Admin/Super Admin accounts, sign-in/out excluded. */
  scope?:    'all' | 'admin';
}

export interface AuditLogActor {
  id:          string;
  displayName: string;
  userName:    string;
  avatar:      string | null;
  role?:       string | null;
}

export interface AuditLogFacets {
  actions:   string[];
  resources: string[];
  actors:    AuditLogActor[];
}

// The whole /audit-logs API is Super Admin only (backend audit.router.ts).
@Injectable({ providedIn: 'root' })
export class AuditService {
  private api = inject(ApiService);

  getAuditLogs(params: AuditLogFilterParams = {}): Observable<AuditLogResponse> {
    return this.api.get<AuditLogResponse>('/audit-logs', params as Record<string, unknown>);
  }

  getFacets(): Observable<AuditLogFacets> {
    return this.api.get<AuditLogFacets>('/audit-logs/facets');
  }

  /** Server-built CSV of every row matching the filters; the export is itself audited. */
  exportCsv(filters: Omit<AuditLogFilterParams, 'page' | 'limit'> = {}): Observable<string> {
    return this.api.getText('/audit-logs/export', filters as Record<string, unknown>);
  }
}
