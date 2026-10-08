import 'package:flutter_riverpod/misc.dart';
import 'package:tamilya/features/admin_dashboard/data/repositories/admin_dashboard_repository_impl.dart';
import 'package:tamilya/features/admin_dashboard/domain/entities/admin_entities.dart';
import 'package:tamilya/features/admin_dashboard/domain/repositories/admin_dashboard_repository.dart';
import 'package:tamilya/features/auth/domain/entities/app_user.dart';
import 'package:tamilya/features/auth/presentation/controllers/auth_controller.dart';
import 'package:tamilya/features/feed/data/repositories/feed_repository_impl.dart';
import 'package:tamilya/features/feed/domain/entities/post.dart';
import 'package:tamilya/features/feed/domain/repositories/feed_repository.dart';
import 'package:tamilya/features/home/data/repositories/home_repository_impl.dart';
import 'package:tamilya/features/home/domain/entities/home_entities.dart';
import 'package:tamilya/features/home/domain/repositories/home_repository.dart';
import 'package:tamilya/features/notifications/data/notifications_repository_impl.dart';
import 'package:tamilya/features/notifications/domain/notifications_repository.dart';

const testUser = AppUser(
  id: 'u1',
  userName: 'jo',
  displayName: 'Jo Kumar',
  role: 'USER',
  email: 'jo@example.com',
  country: 'India',
);
const testAdmin = AppUser(
  id: 'a1',
  userName: 'boss',
  displayName: 'Meena Admin',
  role: 'ADMIN',
  email: 'admin@example.com',
);

/// Signed in from the start; logout just flips the state.
class FakeAuthController extends AuthController {
  FakeAuthController(this.user);

  final AppUser user;

  @override
  AuthState build() => Authenticated(user);

  @override
  Future<void> logout() async => state = const Unauthenticated();
}

final _now = DateTime.now();

class FakeFeedRepository implements FeedRepository {
  final posts = [
    Post(
      id: 'p1',
      content: 'Welcome to Chennai Tamils!',
      type: PostType.general,
      author: const PostAuthor(id: 'u2', userName: 'priya', displayName: 'Priya S'),
      communityId: 'c1',
      communityName: 'Chennai Tamils',
      createdAt: _now.subtract(const Duration(hours: 2)),
      likeCount: 2,
    ),
    Post(
      id: 'p2',
      content: 'Need help moving house this weekend',
      type: PostType.help,
      author: const PostAuthor(id: 'u3', userName: 'kavi', displayName: 'Kavi'),
      communityId: 'c1',
      communityName: 'Chennai Tamils',
      createdAt: _now.subtract(const Duration(hours: 5)),
    ),
  ];

  @override
  Future<List<Post>> getJoinedFeed({int limit = 20}) async => posts;

  @override
  Future<int> like(String postId) async =>
      posts.firstWhere((p) => p.id == postId).likeCount + 1;

  @override
  Future<int> unlike(String postId) async => posts.firstWhere((p) => p.id == postId).likeCount;

  @override
  Future<void> save(String postId) async {}

  @override
  Future<void> unsave(String postId) async {}

  @override
  Future<List<PostComment>> getComments(String postId, {int page = 1, int limit = 20}) async => [];

  @override
  Future<PostComment> addComment(String postId, String content) async =>
      PostComment(id: 'new', content: content);
}

class FakeHomeRepository implements HomeRepository {
  final suggestions = [
    const CommunitySuggestion(id: 'c9', name: 'Tamil Coders', categoryName: 'Technology', memberCount: 12),
  ];

  @override
  Future<UserActivityStats> getActivityStats() async => const UserActivityStats(
        joinedCommunities: 3,
        userBusinesses: 1,
        userEvents: 2,
        userJobs: 4,
      );

  @override
  Future<List<JobSummary>> getLatestJobs({int limit = 4}) async => [
        JobSummary(
          id: 'j1',
          title: 'Delivery Driver',
          companyName: 'Raja Travels',
          salaryMin: 20000,
          salaryMax: 30000,
          salaryCurrency: 'INR',
          city: 'Chennai',
          createdAt: _now,
        ),
      ];

  @override
  Future<List<CommunitySuggestion>> getSuggestedCommunities({int limit = 3}) async => suggestions;

  @override
  Future<void> joinCommunity(String communityId) async {}

  @override
  Future<List<EventSummary>> getUpcomingEvents({String? country, int limit = 3}) async => [
        EventSummary(id: 'e1', title: 'Pongal Meetup', eventDate: DateTime(2026, 10, 12), mode: 'Online'),
      ];

  @override
  Future<List<BusinessSummary>> getFeaturedBusinesses({int limit = 3}) async => [
        const BusinessSummary(id: 'b1', name: 'Anna Stores', categoryName: 'Grocery', city: 'Madurai'),
      ];
}

class FakeAdminDashboardRepository implements AdminDashboardRepository {
  final growthRequests = <(DateTime, DateTime)>[];

  @override
  Future<AdminStats> getStats() async => AdminStats(
        totalUsers: 120,
        totalCommunities: 14,
        totalBusinesses: 25,
        totalEvents: 9,
        totalJobs: 11,
        totalStudents: 6,
        pendingPosts: 2,
        pendingCommunityApproval: 3,
        pendingBusinessVerification: 1,
        activeToday: 17,
        activeWeek: 40,
        activeMonth: 60,
        recentActivity: [
          ActivityItem(type: 'user', message: 'New user registered: Arun', createdAt: _now),
          ActivityItem(
            type: 'job',
            message: 'New job: "Driver" by Priya',
            createdAt: _now.subtract(const Duration(days: 1)),
          ),
        ],
        newestUsers: [NewMember(id: 'n1', displayName: 'Arun K', userName: 'arun', createdAt: _now)],
      );

  @override
  Future<GrowthChart> getGrowth({required DateTime from, required DateTime to}) async {
    growthRequests.add((from, to));
    final days = to.difference(from).inDays + 1;
    return GrowthChart(
      labels: [for (var i = 0; i < days; i++) from.add(Duration(days: i))],
      users: List.filled(days, 1),
      communities: List.filled(days, 0),
      posts: List.filled(days, 2),
      eventsUpcoming: 4,
      eventsPast30d: 2,
      businessActive: 5,
      businessTotal: 8,
      jobActive: 1,
      jobTotal: 2,
    );
  }

  @override
  Future<CommunityAnalytics> getCommunityAnalytics() async =>
      const CommunityAnalytics(total: 10, totalMembers: 230);

  @override
  Future<List<AuditLogEntry>> getRecentAuditLogs({int limit = 5}) async => [
        AuditLogEntry(id: 'l1', action: 'POST_APPROVED', resource: 'posts', createdAt: _now),
      ];

  @override
  Future<int> getPendingApprovalTotal() async => 7;
}

class FakeNotificationsRepository implements NotificationsRepository {
  @override
  Future<int> getUnreadCount() async => 3;
}

/// Provider overrides for a signed-in app backed entirely by fakes.
List<Override> signedInOverrides(
  AppUser user, {
  FakeFeedRepository? feed,
  FakeHomeRepository? home,
  FakeAdminDashboardRepository? admin,
}) =>
    [
      authControllerProvider.overrideWith(() => FakeAuthController(user)),
      feedRepositoryProvider.overrideWithValue(feed ?? FakeFeedRepository()),
      homeRepositoryProvider.overrideWithValue(home ?? FakeHomeRepository()),
      adminDashboardRepositoryProvider.overrideWithValue(admin ?? FakeAdminDashboardRepository()),
      notificationsRepositoryProvider.overrideWithValue(FakeNotificationsRepository()),
    ];
