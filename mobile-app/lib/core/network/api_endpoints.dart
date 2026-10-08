/// Paths relative to `API_BASE_URL` (which already ends in `/api`).
/// Same routes the Angular app calls — see `backend/src/app.ts`.
abstract final class ApiEndpoints {
  static const login = '/auth/login';
  static const register = '/auth/register';
  static const refresh = '/auth/refresh';
  static const logout = '/auth/logout';
  static const me = '/auth/me';
  static String checkUsername(String username) =>
      '/auth/check-username/${Uri.encodeComponent(username)}';
  static const lookupUser = '/auth/lookup-user';
  static const forgotPasswordSendOtp = '/auth/forgot-password/send-otp';
  static const resetPasswordVerify = '/auth/reset-password/verify';

  // Standalone OTP endpoints (registration phone verification).
  static const sendOtp = '/send-otp';
  static const verifyOtp = '/verify-otp';

  static const countries = '/master-data/countries';

  // Posts (community stream)
  static const posts = '/posts';
  static String postLike(String id) => '/posts/${Uri.encodeComponent(id)}/like';
  static String postSave(String id) => '/posts/${Uri.encodeComponent(id)}/save';
  static String postComments(String id) =>
      '/posts/${Uri.encodeComponent(id)}/comments';

  // Listings
  static const jobs = '/jobs';
  static const events = '/events';
  static const business = '/business';

  // Communities
  static const communitiesSuggested = '/communities/suggested';
  static String communityJoin(String id) =>
      '/communities/${Uri.encodeComponent(id)}/join';
  static const communityAnalytics = '/communities/analytics';

  // Users (dashboards — the backend shapes the response by role)
  static const usersDashboard = '/users/dashboard';
  static const usersCharts = '/users/charts';
  static const auditLogs = '/users/audit-logs';

  // Counters
  static const notificationsUnreadCount = '/notifications/unread-count';

  /// Admin approval queue size: `posts`, `communities`, `business`, `jobs`, `events`.
  static String pendingCount(String resource) => '/$resource/pending-count';
  static const studentVerificationQueueCount =
      '/student-connect/verification-queue-count';
}
