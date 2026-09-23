import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { ApiService } from './api.service';
import {
  AdminStudentStats,
  AdminStudentRow,
  AdminStudentDetail,
  AdminStudentReport,
  AdminStudentStatus,
  AdminUniversity,
  AdminCourse,
  PaginatedResponse,
  StudentReportReason,
  StudentReportStatus,
  StudyLevel,
} from '../models';

export interface AdminStudentsQueryParams {
  page?: number;
  limit?: number;
  search?: string;
  status?: AdminStudentStatus | '';
  active?: 'true' | 'false' | '';
  countryId?: number | null;
  studyLevel?: StudyLevel | '';
  mentorOnly?: 'true' | '';
  sortBy?: 'joined' | 'name' | 'country' | 'status';
  sortDir?: 'asc' | 'desc';
}

export interface AdminReportsQueryParams {
  page?: number;
  limit?: number;
  search?: string;
  status?: StudentReportStatus | '';
  reason?: StudentReportReason | '';
  sortDir?: 'asc' | 'desc';
}

export interface AdminUniversitiesQueryParams {
  page?: number;
  limit?: number;
  search?: string;
  countryId?: number | null;
}

export interface AdminCoursesQueryParams {
  page?: number;
  limit?: number;
  search?: string;
}

export interface UniversityPayload {
  name: string;
  countryId: number;
  regionId?: number | null;
  cityId?: number | null;
}

/** Admin-only API for the Student Module page (overview, directory,
 * reports, universities & courses). Verification itself lives on the
 * Approval page via StudentConnectService. */
@Injectable({ providedIn: 'root' })
export class AdminStudentService {
  private api = inject(ApiService);

  // ── Overview ──
  getStats(): Observable<AdminStudentStats> {
    return this.api.get<AdminStudentStats>('/student-connect/admin/stats');
  }

  // ── Directory ──
  listStudents(params: AdminStudentsQueryParams = {}): Observable<PaginatedResponse<AdminStudentRow>> {
    return this.api.get<PaginatedResponse<AdminStudentRow>>('/student-connect/admin/profiles', params);
  }

  getStudent(userId: string): Observable<AdminStudentDetail> {
    return this.api.get<AdminStudentDetail>(`/student-connect/admin/profiles/${userId}`);
  }

  setActive(userId: string, isActive: boolean): Observable<{ message: string }> {
    return this.api.patch<{ message: string }>(`/student-connect/admin/profiles/${userId}/status`, { isActive });
  }

  revokeVerification(userId: string, reason: string): Observable<{ message: string }> {
    return this.api.post<{ message: string }>(`/student-connect/admin/profiles/${userId}/revoke-verification`, { reason });
  }

  // ── Reports ──
  listReports(params: AdminReportsQueryParams = {}): Observable<PaginatedResponse<AdminStudentReport>> {
    return this.api.get<PaginatedResponse<AdminStudentReport>>('/student-connect/admin/reports', params);
  }

  resolveReport(
    id: string,
    body: { status: 'reviewed' | 'dismissed'; adminNote?: string; deactivateTarget?: boolean },
  ): Observable<{ message: string }> {
    return this.api.patch<{ message: string }>(`/student-connect/admin/reports/${id}`, body);
  }

  // ── Universities ──
  listUniversities(params: AdminUniversitiesQueryParams = {}): Observable<PaginatedResponse<AdminUniversity>> {
    return this.api.get<PaginatedResponse<AdminUniversity>>('/master-data/admin/universities', params);
  }

  createUniversity(body: UniversityPayload): Observable<AdminUniversity> {
    return this.api.post<AdminUniversity>('/master-data/admin/universities', body);
  }

  updateUniversity(id: number, body: Partial<UniversityPayload>): Observable<AdminUniversity> {
    return this.api.patch<AdminUniversity>(`/master-data/admin/universities/${id}`, body);
  }

  deleteUniversity(id: number): Observable<{ message: string }> {
    return this.api.delete<{ message: string }>(`/master-data/admin/universities/${id}`);
  }

  // ── Courses ──
  listCourses(params: AdminCoursesQueryParams = {}): Observable<PaginatedResponse<AdminCourse>> {
    return this.api.get<PaginatedResponse<AdminCourse>>('/master-data/admin/courses', params);
  }

  createCourse(name: string): Observable<AdminCourse> {
    return this.api.post<AdminCourse>('/master-data/admin/courses', { name });
  }

  updateCourse(id: number, name: string): Observable<AdminCourse> {
    return this.api.patch<AdminCourse>(`/master-data/admin/courses/${id}`, { name });
  }

  deleteCourse(id: number): Observable<{ message: string }> {
    return this.api.delete<{ message: string }>(`/master-data/admin/courses/${id}`);
  }
}
