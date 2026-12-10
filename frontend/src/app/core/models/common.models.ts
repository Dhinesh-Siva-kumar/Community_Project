import type { User } from './user.models';

export interface AuthResponse {
  accessToken: string;
  refreshToken: string;
  user: User;
}

/** `/auth/google/initiate`: either asks for a username (new account) or carries the session. */
export interface GoogleAuthResponse extends Partial<AuthResponse> {
  needsUsername?: boolean;
  suggestedUsername?: string;
  isNewUser?: boolean;
}

/** `/auth/google/complete` */
export type GoogleCompleteResponse = AuthResponse & { isNewUser?: boolean };

/** `/auth/check-username/:username` */
export interface UsernameCheckResponse {
  exists: boolean;
}

export interface PaginatedResponse<T> {
  data: T[];
  total: number;
  page: number;
  limit: number;
  totalPages: number;
}

export interface DashboardStats {
  // Admin fields
  totalUsers?: number;
  totalCommunities?: number;
  totalPosts?: number;
  pendingPosts?: number;
  totalBusinesses?: number;
  totalEvents?: number;
  totalJobs?: number;
  totalStudents?: number;
  blockedUsers?: number;
  pendingUserVerification?: number;
  pendingBusinessVerification?: number;
  pendingJobApproval?: number;
  pendingCommunityApproval?: number;
  pendingEventApproval?: number;
  activeToday?: number;
  activeWeek?: number;
  activeMonth?: number;
  pendingStudentVerification?: number;
  reportsToReview?: number;
  communityEmergencyRequests?: number;
  recentActivity?: { type: string; message: string; createdAt: string }[];
  newestUsers?: { id: string; displayName: string | null; userName: string | null; createdAt: string }[];
  // User fields (returned by backend for USER role)
  joinedCommunities?: number;
  userPosts?: number;
  userBusinesses?: number;
  userEvents?: number;
  userJobs?: number;
}

export interface ChartData {
  labels:          string[];
  users:           number[];
  communities:     number[];
  posts:           number[];
  eventsUpcoming:  number;
  eventsPast30d:   number;
  businessActive:  number;
  businessTotal:   number;
  jobActive:       number;
  jobTotal:        number;
}
