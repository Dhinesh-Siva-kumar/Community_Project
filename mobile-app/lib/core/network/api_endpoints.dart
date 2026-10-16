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
  static const googleInitiate = '/auth/google/initiate';
  static const googleComplete = '/auth/google/complete';

  // Standalone OTP endpoints (registration phone verification).
  static const sendOtp = '/send-otp';
  static const verifyOtp = '/verify-otp';

  static const countries = '/master-data/countries';

  // Posts (community stream)
  static const posts = '/posts';
  static const myPosts = '/posts/mine';
  static const pendingPosts = '/posts/pending';
  static String post(String id) => '/posts/${_e(id)}';
  static String postLike(String id) => '/posts/${_e(id)}/like';
  static String postSave(String id) => '/posts/${_e(id)}/save';
  static String postComments(String id) => '/posts/${_e(id)}/comments';

  /// Admin review: `approve`, `reject` or `request-more-info`.
  static String postReview(String id, String action) => '/posts/${_e(id)}/$action';

  // Listings
  static const jobs = '/jobs';
  static const events = '/events';
  static const business = '/business';

  // Communities
  static const communities = '/communities';
  static const communitiesSuggested = '/communities/suggested';
  static const pendingCommunities = '/communities/pending';
  static String community(String id) => '/communities/${_e(id)}';
  static String communityJoin(String id) => '/communities/${_e(id)}/join';
  static String communityLeave(String id) => '/communities/${_e(id)}/leave';
  static String communityMembers(String id) => '/communities/${_e(id)}/members';
  static const communityAnalytics = '/communities/analytics';

  /// Admin review: `approve`, `reject` or `request-more-info`.
  static String communityReview(String id, String action) =>
      '/communities/${_e(id)}/$action';

  // Users (dashboards — the backend shapes the response by role)
  static const usersDashboard = '/users/dashboard';
  static const usersCharts = '/users/charts';
  static const auditLogs = '/users/audit-logs';

  // Notifications
  static const notifications = '/notifications';
  static const notificationsUnreadCount = '/notifications/unread-count';
  static const notificationsReadAll = '/notifications/read-all';
  static String notificationRead(String id) => '/notifications/${_e(id)}/read';

  // Counters

  /// Admin approval queue size: `posts`, `communities`, `business`, `jobs`, `events`.
  static String pendingCount(String resource) => '/$resource/pending-count';
  static const studentVerificationQueueCount =
      '/student-connect/verification-queue-count';

  static String _e(String id) => Uri.encodeComponent(id);
}
