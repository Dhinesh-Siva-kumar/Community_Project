import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { ApiService } from './api.service';
import { Report, ReportReason, ReportStatus, ReportTargetType } from '../models';

export interface AdminListReportsParams {
  page?: number;
  limit?: number;
  status?: ReportStatus;
  targetType?: ReportTargetType;
  targetId?: string;
  reason?: ReportReason;
  search?: string;
}

export interface AdminResolveReportParams {
  status: 'REVIEWED' | 'DISMISSED';
  adminNote?: string;
  blockTarget?: boolean;
}

/** Generic cross-entity reports (`/api/reports`) — Posts/Users/Businesses/Jobs/Communities/Events. */
@Injectable({ providedIn: 'root' })
export class ReportService {
  private api = inject(ApiService);

  createReport(targetType: ReportTargetType, targetId: string, reason: ReportReason, details?: string): Observable<Report> {
    return this.api.post<Report>('/reports', { targetType, targetId, reason, details });
  }

  getPendingCount(): Observable<{ count: number }> {
    return this.api.get<{ count: number }>('/reports/pending-count');
  }

  adminList(params: AdminListReportsParams = {}): Observable<{ data: Report[]; pagination: { page: number; limit: number; total: number; totalPages: number } }> {
    return this.api.get('/reports', params);
  }

  adminResolve(reportId: string, params: AdminResolveReportParams): Observable<{ message: string }> {
    return this.api.patch<{ message: string }>(`/reports/${reportId}`, params);
  }
}
