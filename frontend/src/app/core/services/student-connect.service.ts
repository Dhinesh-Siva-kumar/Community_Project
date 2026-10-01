import { Injectable, inject, signal, computed } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Observable, tap } from 'rxjs';
import { environment } from '../../../environments/environment';
import { ApiService } from './api.service';
import {
  StudentConnectConfig,
  StudentProfile,
  StudentDirectoryEntry,
  StudentPublicProfile,
  StudentConnectionRequest,
  StudentConnection,
  StudentReport,
  StudentReportReason,
  StudentChatThread,
  StudentChatMessage,
  PaginatedResponse,
  StudyLevel,
  MentoringType,
  StudentVerificationQueueRow,
  UploadedVerificationDocument,
  StudentConnectShowcase,
  GraduateStatus,
  AvailabilityStatus,
} from '../models';

export interface VerificationQueueQueryParams {
  page?: number;
  limit?: number;
  search?: string;
  country?: string;
  dateFrom?: string;
  dateTo?: string;
  sortBy?: 'joined' | 'name' | 'submitter' | 'country';
  sortDir?: 'asc' | 'desc';
  /** 'student' = profile verification (default); 'mentor' = mentor applications. */
  type?: 'student' | 'mentor';
}

export interface RegisterStudentProfilePayload {
  firstName: string;
  photoUrl?: string;
  countryId: number;
  regionId?: number;
  cityId?: number;
  cityFreeText?: string;
  universityId?: number;
  universityFreeText?: string;
  course: string;
  courseId?: number;
  graduateStatus?: GraduateStatus;
  studyLevel: StudyLevel;
  yearOfStudy: string;
  languages: string[];
  shortIntro: string;
  previousCountryId?: number;
  academicBackground?: string;
  areasOfHelp?: string[];
  /** Reference returned by uploadVerificationDocument(). */
  verificationDocument?: string;
}

/** Nullable fields clear a previously saved value. */
export type UpdateStudentProfilePayload = Partial<Omit<RegisterStudentProfilePayload,
  'regionId' | 'cityId' | 'cityFreeText' | 'universityId' | 'universityFreeText' | 'previousCountryId' | 'photoUrl' | 'verificationDocument' | 'courseId'>> & {
  regionId?: number | null;
  cityId?: number | null;
  cityFreeText?: string | null;
  universityId?: number | null;
  universityFreeText?: string | null;
  previousCountryId?: number | null;
  photoUrl?: string | null;
  verificationDocument?: string | null;
  courseId?: number | null;
  mentoringType?: MentoringType;
};

export interface ApplyMentorPayload {
  guidanceAreas: string[];
  mentoringType?: MentoringType;
  availabilityStatus?: AvailabilityStatus;
  mentorBio?: string;
}

export interface UpdateMentorSettingsPayload {
  guidanceAreas?: string[];
  mentoringType?: MentoringType;
  availabilityStatus?: AvailabilityStatus;
  mentorBio?: string | null;
  /** false = step back (inactive); true = come back without a new review. */
  active?: boolean;
}

export interface SearchStudentsQueryParams {
  q?: string;
  countryId?: number;
  regionId?: number;
  cityId?: number;
  universityId?: number;
  courseId?: number;
  studyLevel?: StudyLevel;
  graduateStatus?: GraduateStatus;
  language?: string;
  guidanceArea?: string;
  availability?: AvailabilityStatus;
  mentoringType?: 'free' | 'paid';
  verifiedOnly?: boolean;
  mentorOnly?: boolean;
  freeOnly?: boolean;
  page?: number;
  limit?: number;
}

export interface StudentSearchResponse extends PaginatedResponse<StudentDirectoryEntry> {
  /** Real verified-mentor counts for the selected university / course (null when not selected). */
  summary?: { mentorsAtUniversity: number | null; mentorsForCourse: number | null };
}

@Injectable({ providedIn: 'root' })
export class StudentConnectService {
  private api = inject(ApiService);
  private http = inject(HttpClient);

  /** Which concept (Contact Sharing vs In-App Chat, see STUDENT_CONNECT_SPEC.md
   * §2) the backend currently has active — fetched once and read via the
   * computed signals below everywhere the UI needs to branch. */
  private config = signal<StudentConnectConfig | null>(null);
  chatEnabled = computed(() => this.config()?.chatEnabled ?? false);
  paidMentoringSelectable = computed(() => this.config()?.paidMentoringSelectable ?? false);
  /** Category → guidance-area keys (server-driven); empty until config loads. */
  guidanceAreaGroups = computed(() => Object.entries(this.config()?.guidanceAreaGroups ?? {})
    .map(([group, keys]) => ({ group, keys })));

  loadConfig(): Observable<StudentConnectConfig> {
    return this.api.get<StudentConnectConfig>('/student-connect/config').pipe(
      tap((c) => this.config.set(c)),
    );
  }

  /** Public aggregate counts (no personal data) — works for guests too. */
  getShowcase(): Observable<StudentConnectShowcase> {
    return this.api.get<StudentConnectShowcase>('/student-connect/showcase');
  }

  // ── Profile ──
  getMyProfile(): Observable<StudentProfile> {
    return this.api.get<StudentProfile>('/student-connect/me');
  }

  registerProfile(data: RegisterStudentProfilePayload): Observable<StudentProfile> {
    return this.api.post<StudentProfile>('/student-connect/register', data);
  }

  updateMyProfile(data: UpdateStudentProfilePayload): Observable<StudentProfile> {
    return this.api.patch<StudentProfile>('/student-connect/me', data);
  }

  // ── Verification document (private: owner / admin only) ──
  uploadVerificationDocument(file: File): Observable<UploadedVerificationDocument> {
    return this.api.postWithFile<UploadedVerificationDocument>('/student-connect/verification-document', {}, [{ field: 'file', file }]);
  }

  /**
   * Opens a student's verification document in a new tab. It sits behind
   * auth, so it can't be a plain link: fetch it as a blob (the interceptor
   * adds the token) and hand the tab an object URL. The tab is opened
   * synchronously, inside the click, so popup blockers allow it.
   */
  openVerificationDocument(userId: string): void {
    const tab = window.open('', '_blank');
    this.http.get(`${environment.apiUrl}/student-connect/verification-document/${userId}`, { responseType: 'blob' }).subscribe({
      next: (blob) => {
        const url = URL.createObjectURL(blob);
        if (tab) tab.location.href = url; else window.open(url, '_blank');
        setTimeout(() => URL.revokeObjectURL(url), 60_000);
      },
      error: () => tab?.close(),
    });
  }

  // ── Discover ──
  search(query: SearchStudentsQueryParams = {}): Observable<StudentSearchResponse> {
    return this.api.get<StudentSearchResponse>('/student-connect/search', query);
  }

  // ── Student Mentor ──
  applyForMentor(data: ApplyMentorPayload): Observable<StudentProfile> {
    return this.api.post<StudentProfile>('/student-connect/mentor/apply', data);
  }

  updateMentorSettings(data: UpdateMentorSettingsPayload): Observable<StudentProfile> {
    return this.api.patch<StudentProfile>('/student-connect/mentor/me', data);
  }

  getProfile(userId: string): Observable<StudentPublicProfile> {
    return this.api.get<StudentPublicProfile>(`/student-connect/profile/${userId}`);
  }

  // ── Connections ──
  createConnectionRequest(toUserId: string, message: string, topic?: string): Observable<StudentConnectionRequest> {
    return this.api.post<StudentConnectionRequest>('/student-connect/connections/requests', { toUserId, message, topic });
  }

  listConnectionRequests(): Observable<{ received: StudentConnectionRequest[]; sent: StudentConnectionRequest[] }> {
    return this.api.get<{ received: StudentConnectionRequest[]; sent: StudentConnectionRequest[] }>('/student-connect/connections/requests');
  }

  acceptConnectionRequest(id: string): Observable<StudentConnection> {
    return this.api.post<StudentConnection>(`/student-connect/connections/requests/${id}/accept`);
  }

  declineConnectionRequest(id: string): Observable<{ message: string }> {
    return this.api.post<{ message: string }>(`/student-connect/connections/requests/${id}/decline`);
  }

  listConnections(): Observable<StudentConnection[]> {
    return this.api.get<StudentConnection[]>('/student-connect/connections');
  }

  // ── Saved ──
  toggleSaved(userId: string): Observable<{ saved: boolean }> {
    return this.api.post<{ saved: boolean }>(`/student-connect/saved/${userId}`);
  }

  listSaved(): Observable<StudentDirectoryEntry[]> {
    return this.api.get<StudentDirectoryEntry[]>('/student-connect/saved');
  }

  // ── Report / Block ──
  createReport(targetUserId: string, reason: StudentReportReason, messageId?: string): Observable<StudentReport> {
    return this.api.post<StudentReport>('/student-connect/reports', { targetUserId, reason, messageId });
  }

  blockUser(userId: string): Observable<{ message: string }> {
    return this.api.post<{ message: string }>(`/student-connect/block/${userId}`);
  }

  // ── Chat (Model B only — 404s under Contact Sharing) ──
  listChatThreads(): Observable<StudentChatThread[]> {
    return this.api.get<StudentChatThread[]>('/student-connect/chat/threads');
  }

  listChatMessages(threadId: string, before?: string, limit = 30): Observable<StudentChatMessage[]> {
    return this.api.get<StudentChatMessage[]>(`/student-connect/chat/threads/${threadId}/messages`, { before, limit });
  }

  sendChatMessage(threadId: string, text: string): Observable<StudentChatMessage> {
    return this.api.post<StudentChatMessage>(`/student-connect/chat/threads/${threadId}/messages`, { text });
  }

  markThreadRead(threadId: string): Observable<{ message: string }> {
    return this.api.post<{ message: string }>(`/student-connect/chat/threads/${threadId}/read`);
  }

  // ── Admin — verification queue (Approval page ▸ Student Verification tab) ──
  listVerificationQueue(params: VerificationQueueQueryParams = {}): Observable<PaginatedResponse<StudentVerificationQueueRow>> {
    return this.api.get<PaginatedResponse<StudentVerificationQueueRow>>('/student-connect/verification-queue', params);
  }

  getVerificationQueueCount(): Observable<{ count: number; mentorCount: number }> {
    return this.api.get<{ count: number; mentorCount: number }>('/student-connect/verification-queue-count');
  }

  approveMentor(userId: string): Observable<{ message: string }> {
    return this.api.post<{ message: string }>(`/student-connect/verification-queue/${userId}/approve-mentor`);
  }

  rejectMentor(userId: string, reason: string): Observable<{ message: string }> {
    return this.api.post<{ message: string }>(`/student-connect/verification-queue/${userId}/reject-mentor`, { reason });
  }

  approveVerification(userId: string): Observable<{ message: string }> {
    return this.api.post<{ message: string }>(`/student-connect/verification-queue/${userId}/approve`);
  }

  /** "Reject" in the spec's terms — the profile stays pending with the reason
   * attached (read-only NEEDS_INFO in the queue until the student edits it). */
  requestVerificationInfo(userId: string, reason: string): Observable<{ message: string }> {
    return this.api.post<{ message: string }>(`/student-connect/verification-queue/${userId}/request-info`, { reason });
  }

  getThreadForModeration(threadId: string): Observable<StudentChatMessage[]> {
    return this.api.get<StudentChatMessage[]>(`/student-connect/chat-threads/${threadId}/messages/moderation`);
  }
}
