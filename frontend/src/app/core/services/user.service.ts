import { Injectable, inject } from '@angular/core';
import { Observable, forkJoin, of } from 'rxjs';
import { map, switchMap } from 'rxjs/operators';
import { ApiService } from './api.service';
import {
  User, UserDetail, UserListResponse, AuditLog, AuditLogResponse,
  NotificationType, PaginatedResponse, DashboardStats, ChartData, BlockedMember,
  MemberPreview, MemberSuggestion, MemberProfile, ProfileCommunity, ProfileActivity,
  FollowListItem,
} from '../models';

export interface FollowActionResult {
  followStatus: 'NONE' | 'PENDING' | 'ACCEPTED';
  followers: number;
  following: number;
}
import { FORM_DATA_FIELD_NAMES } from '../constants/upload.constants';

export interface AdminCreateUserPayload {
  userName:    string;
  displayName: string;
  email?:      string;
  phoneNo?:    string;
  password:    string;
  countryId?:  number;
  // Only honored by the backend when the caller is SUPER_ADMIN; omit/undefined -> USER.
  role?:       'USER' | 'ADMIN' | 'SUPER_ADMIN';
}

export interface UserFilterParams {
  page?:    number;
  limit?:   number;
  search?:  string;
  role?:    'ADMIN' | 'USER' | 'SUPER_ADMIN' | '';
  status?:  'active' | 'blocked' | 'deactivated' | 'trusted' | '';
  joined?:  'today' | '7d' | '30d' | '90d' | '';
  country?: string;
  heardAbout?: string;
  sortBy?:  'name' | 'email' | 'joined' | 'role';
  sortDir?: 'asc' | 'desc';
}

export interface BroadcastPayload {
  type:      NotificationType;
  message:   string;
  recipient: 'all' | 'role' | 'user';
  role?:     'ADMIN' | 'USER' | 'SUPER_ADMIN';
  userId?:   string;
}

@Injectable({ providedIn: 'root' })
export class UserService {
  private api = inject(ApiService);

  // ── Self-service ──────────────────────────────────────────────────────────
  getProfile(): Observable<User> {
    return this.api.get<User>('/users/profile');
  }

   updateProfile(data: Record<string, any>, avatar?: File): Observable<User> {
     if (avatar) {
       return this.api.putWithFile<User>('/users/profile', data, [{ field: FORM_DATA_FIELD_NAMES.AVATAR, file: avatar }]);
     }
     return this.api.put<User>('/users/profile', data);
   }

  /** Changes the signed-in user's own password; the server re-checks the current one. */
  changePassword(currentPassword: string, newPassword: string): Observable<{ success: boolean; message: string }> {
    return this.api.put<{ success: boolean; message: string }>('/users/password', { currentPassword, newPassword });
  }

  setChatAllowed(chatAllowed: boolean): Observable<{ chatAllowed: boolean; showPresence: boolean }> {
    return this.api.put<{ chatAllowed: boolean; showPresence: boolean }>('/users/chat-settings', { chatAllowed });
  }

  setShowPresence(showPresence: boolean): Observable<{ chatAllowed: boolean; showPresence: boolean }> {
    return this.api.put<{ chatAllowed: boolean; showPresence: boolean }>('/users/chat-settings', { showPresence });
  }

  getDashboardStats(): Observable<DashboardStats> {
    return this.api.get<DashboardStats>('/users/dashboard');
  }

  getChartData(from?: string, to?: string): Observable<ChartData> {
    const params: Record<string, string> = {};
    if (from) params['from'] = from;
    if (to) params['to'] = to;
    return this.api.get<ChartData>('/users/charts', params);
  }

  // ── Admin — list & detail ─────────────────────────────────────────────────
  getUsers(params?: UserFilterParams): Observable<UserListResponse> {
    const clean: Record<string, any> = {};
    if (params) {
      Object.entries(params).forEach(([k, v]) => {
        if (v !== null && v !== undefined && v !== '') clean[k] = v;
      });
    }
    return this.api.get<UserListResponse>('/users', clean);
  }

  getUserById(id: string): Observable<UserDetail> {
    return this.api.get<UserDetail>(`/users/${id}`);
  }

  // ── Admin — create / modify ───────────────────────────────────────────────
  adminCreateUser(payload: AdminCreateUserPayload): Observable<User> {
    return this.api.post<User>('/users', payload);
  }

  // ── Self-service — account deletion & member blocking ──────────────────
  /** Permanently deletes the signed-in user's own account (Play / App Store requirement). */
  deleteOwnAccount(): Observable<{ success: boolean; message: string }> {
    return this.api.delete<{ success: boolean; message: string }>('/users/me', { confirm: 'DELETE' });
  }

  /** Active members matching `search` (name or username); excludes you, admins and blocked pairs. */
  searchMembers(search: string, page = 1, limit = 12): Observable<PaginatedResponse<MemberPreview>> {
    return this.api.get<PaginatedResponse<MemberPreview>>('/users/members', { search, page, limit });
  }

  /** People you share communities with and have not messaged yet. `offset` pages through them. */
  getMemberSuggestions(limit = 8, offset = 0): Observable<MemberSuggestion[]> {
    return this.api.get<MemberSuggestion[]>('/users/members/suggestions', { limit, offset });
  }

  /** Public profile of any member (404 when missing, inactive or blocked in either direction). */
  getMemberProfile(userId: string): Observable<MemberProfile> {
    return this.api.get<MemberProfile>(`/users/members/${userId}`);
  }

  getMemberCommunities(userId: string, page = 1, limit = 12): Observable<PaginatedResponse<ProfileCommunity>> {
    return this.api.get<PaginatedResponse<ProfileCommunity>>(`/users/members/${userId}/communities`, { page, limit });
  }

  getMemberActivity(userId: string, page = 1, limit = 15): Observable<{ data: ProfileActivity[]; page: number; limit: number; hasMore: boolean }> {
    return this.api.get<{ data: ProfileActivity[]; page: number; limit: number; hasMore: boolean }>(
      `/users/members/${userId}/activity`, { page, limit });
  }

  getBlockedMembers(): Observable<BlockedMember[]> {
    return this.api.get<BlockedMember[]>('/users/blocks');
  }

  blockMember(userId: string): Observable<{ success: boolean }> {
    return this.api.post<{ success: boolean }>(`/users/blocks/${userId}`, {});
  }

  unblockMember(userId: string): Observable<{ success: boolean }> {
    return this.api.delete<{ success: boolean }>(`/users/blocks/${userId}`);
  }

  // ── Follows ────────────────────────────────────────────────────────────────
  followMember(userId: string): Observable<FollowActionResult> {
    return this.api.post<FollowActionResult>(`/users/members/${userId}/follow`, {});
  }

  /** Also cancels my own pending request to this user — same action, same direction. */
  unfollowMember(userId: string): Observable<FollowActionResult> {
    return this.api.delete<FollowActionResult>(`/users/members/${userId}/follow`);
  }

  /** Owner removes someone who follows them — the opposite direction from unfollowMember. */
  removeFollower(userId: string): Observable<{ success: boolean }> {
    return this.api.delete<{ success: boolean }>(`/users/followers/${userId}`);
  }

  getFollowers(userId: string, page = 1, limit = 20, search?: string): Observable<PaginatedResponse<FollowListItem>> {
    return this.api.get<PaginatedResponse<FollowListItem>>(`/users/members/${userId}/followers`, { page, limit, search });
  }

  getFollowing(userId: string, page = 1, limit = 20, search?: string): Observable<PaginatedResponse<FollowListItem>> {
    return this.api.get<PaginatedResponse<FollowListItem>>(`/users/members/${userId}/following`, { page, limit, search });
  }

  getFollowRequests(page = 1, limit = 20): Observable<PaginatedResponse<FollowListItem>> {
    return this.api.get<PaginatedResponse<FollowListItem>>('/users/follow-requests', { page, limit });
  }

  acceptFollowRequest(userId: string): Observable<FollowActionResult> {
    return this.api.post<FollowActionResult>(`/users/follow-requests/${userId}/accept`, {});
  }

  rejectFollowRequest(userId: string): Observable<{ success: boolean }> {
    return this.api.post<{ success: boolean }>(`/users/follow-requests/${userId}/reject`, {});
  }

  setPrivateAccount(isPrivate: boolean): Observable<{ isPrivate: boolean }> {
    return this.api.put<{ isPrivate: boolean }>('/users/privacy', { isPrivate });
  }

  softDeleteUser(id: string): Observable<{ success: boolean; message: string }> {
    return this.api.delete<{ success: boolean; message: string }>(`/users/${id}`);
  }

  adminResetPassword(id: string, newPassword: string): Observable<{ success: boolean }> {
    return this.api.post<{ success: boolean }>(`/users/${id}/reset-password`, { newPassword });
  }

  // Super-admin only — the backend rejects this for any other caller.
  changeUserRole(id: string, role: 'USER' | 'ADMIN'): Observable<Partial<User>> {
    return this.api.put<Partial<User>>(`/users/${id}/role`, { role });
  }

  // ── Admin — block / trust ─────────────────────────────────────────────────
  blockUser(id: string): Observable<Partial<User>> {
    return this.api.put<Partial<User>>(`/users/${id}/block`);
  }

  unblockUser(id: string): Observable<Partial<User>> {
    return this.api.put<Partial<User>>(`/users/${id}/unblock`);
  }

  trustUser(id: string): Observable<Partial<User>> {
    return this.api.put<Partial<User>>(`/users/${id}/trust`);
  }

  untrustUser(id: string): Observable<Partial<User>> {
    return this.api.put<Partial<User>>(`/users/${id}/untrust`);
  }

  // ── Admin — audit & notifications ────────────────────────────────────────
  getAuditLogs(params?: { page?: number; limit?: number; action?: string; userId?: string; scope?: 'all' | 'admin' }): Observable<AuditLogResponse> {
    return this.api.get<AuditLogResponse>('/users/audit-logs', params ?? {});
  }

  broadcastNotification(payload: BroadcastPayload): Observable<{ success: boolean; sent: number }> {
    return this.api.post<{ success: boolean; sent: number }>('/users/broadcast', payload);
  }

  // ── Super Admin — export ─────────────────────────────────────────────────
  // Built and audited by the server (GET /users/export, Super Admin only);
  // every user in the system, ignoring the table's current filters.
  exportUsersCsv(): Observable<string> {
    return this.api.getText('/users/export');
  }
}
