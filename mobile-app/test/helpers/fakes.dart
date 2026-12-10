import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:tamilya/core/config/app_config.dart';
import 'package:tamilya/core/network/api_exception.dart';
import 'package:tamilya/core/network/json_utils.dart';
import 'package:tamilya/core/reference/reference_data.dart';
import 'package:tamilya/core/storage/token_storage.dart';
import 'package:tamilya/features/admin_dashboard/data/repositories/admin_dashboard_repository_impl.dart';
import 'package:tamilya/features/admin_dashboard/domain/entities/admin_entities.dart';
import 'package:tamilya/features/admin_dashboard/domain/repositories/admin_dashboard_repository.dart';
import 'package:tamilya/features/admin_tools/data/admin_reports_repository.dart';
import 'package:tamilya/features/admin_tools/data/admin_tools_repository.dart';
import 'package:tamilya/features/approval/data/approval_repository_impl.dart';
import 'package:tamilya/features/approval/domain/approval_repository.dart';
import 'package:tamilya/features/auth/domain/entities/app_user.dart';
import 'package:tamilya/features/auth/domain/entities/auth_entities.dart';
import 'package:tamilya/features/auth/presentation/controllers/auth_controller.dart';
import 'package:tamilya/features/chat/data/chat_repository.dart';
import 'package:tamilya/features/chat/data/chat_socket.dart';
import 'package:tamilya/features/community/data/repositories/community_repository_impl.dart';
import 'package:tamilya/features/community/domain/entities/community.dart';
import 'package:tamilya/features/community/domain/repositories/community_repository.dart';
import 'package:tamilya/features/feed/data/repositories/feed_repository_impl.dart';
import 'package:tamilya/features/feed/domain/entities/post.dart';
import 'package:tamilya/features/feed/domain/repositories/feed_repository.dart';
import 'package:tamilya/features/follows/data/follow_repository.dart';
import 'package:tamilya/features/home/data/repositories/home_repository_impl.dart';
import 'package:tamilya/features/home/domain/entities/home_entities.dart';
import 'package:tamilya/features/home/domain/repositories/home_repository.dart';
import 'package:tamilya/features/listings/data/listings_repository_impl.dart';
import 'package:tamilya/features/listings/domain/listing.dart';
import 'package:tamilya/features/listings/domain/listings_repository.dart';
import 'package:tamilya/features/notifications/data/notifications_repository_impl.dart';
import 'package:tamilya/features/notifications/domain/notifications_repository.dart';
import 'package:tamilya/features/profile/data/profile_repository_impl.dart';
import 'package:tamilya/features/profile/domain/profile.dart';
import 'package:tamilya/features/reels/data/admin_reels_repository.dart';
import 'package:tamilya/features/student_connect/data/admin_students_repository.dart';
import 'package:tamilya/features/student_connect/data/student_connect_repository.dart';

import 'admin_fakes.dart';

export 'admin_fakes.dart';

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

/// Super Admin: the only role that sees the full audit log and user export.
const testSuperAdmin = AppUser(
  id: 'sa1',
  userName: 'chief',
  displayName: 'Kavi Super',
  role: 'SUPER_ADMIN',
  email: 'superadmin@example.com',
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
  Future<List<Post>> getMemberPosts(String userId, {bool mediaOnly = false, int page = 1, int limit = 18}) async =>
      [for (final p in posts) if (p.author.id == userId) p];

  @override
  Future<Post> getPost(String postId) async => posts.firstWhere((p) => p.id == postId);

  @override
  Future<void> deletePost(String postId) async => posts.removeWhere((p) => p.id == postId);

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

  final deletedComments = <String>[];
  final reports = <(String, String?)>[];

  @override
  Future<void> reportPost(String postId, String? reason) async => reports.add((postId, reason));

  @override
  Future<void> deleteComment(String commentId) async => deletedComments.add(commentId);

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

  int jobFetches = 0;

  @override
  Future<List<JobSummary>> getLatestJobs({int limit = 4}) async {
    jobFetches++;
    return [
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
  }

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
  final items = [
    AppNotification(
      id: 'n1',
      type: 'POST_APPROVED',
      message: 'Your post has been approved.',
      relatedEntityId: 'p1',
      createdAt: _now,
    ),
    AppNotification(
      id: 'n2',
      type: 'NEW_LIKE',
      message: 'Priya and 2 others liked your post',
      relatedEntityId: 'p1',
      count: 3,
      createdAt: _now.subtract(const Duration(hours: 1)),
    ),
    AppNotification(
      id: 'n3',
      type: 'WELCOME',
      message: 'Welcome to Tamilya!',
      isRead: true,
      createdAt: _now.subtract(const Duration(days: 3)),
    ),
  ];

  @override
  Future<int> getUnreadCount() async => items.where((n) => !n.isRead).length;

  @override
  Future<Paged<AppNotification>> list({int page = 1}) async => Paged(items: List.of(items));

  @override
  Future<void> markRead(String id) async {
    final i = items.indexWhere((n) => n.id == id);
    if (i >= 0) items[i] = items[i].markedRead();
  }

  @override
  Future<void> markAllRead() async {
    for (var i = 0; i < items.length; i++) {
      items[i] = items[i].markedRead();
    }
  }
}

const _community = Community(
  id: 'c1',
  name: 'Chennai Tamils',
  description: 'Tamils living in and around Chennai.',
  categoryName: 'Culture',
  memberCount: 41,
  postCount: 2,
  isPrivate: true,
  modes: ['ENQUIRE'],
  rules: ['Be kind'],
  createdById: 'someone-else',
  createdByName: 'Arun',
);

class FakeCommunityRepository implements CommunityRepository {
  final communities = [
    _community,
    _community.copyWith(id: 'c2', name: 'Tamil Coders', categoryName: 'Technology', isJoined: true),
  ];
  final created = <({String content, PostType type, int images})>[];
  final myPostsList = <Post>[];

  Map<String, String> lastFilters = const {};

  @override
  Future<Paged<Community>> list({
    int page = 1,
    String? search,
    bool joinedOnly = false,
    Map<String, String> filters = const {},
  }) async {
    lastFilters = filters;
    return Paged(items: [
        for (final c in communities)
          if ((!joinedOnly || c.isJoined) &&
              (search == null || c.name.toLowerCase().contains(search.toLowerCase())))
            c,
      ]);
  }

  @override
  Future<Community> getCommunity(String id) async =>
      communities.firstWhere((c) => c.id == id, orElse: () => _community.copyWith(id: id, status: 'PENDING'));

  @override
  Future<Paged<CommunityMember>> members(String communityId, {int page = 1}) async => const Paged(
        items: [CommunityMember(userId: 'u2', displayName: 'Priya S', userName: 'priya', country: 'India')],
      );

  void _setJoined(String id, bool joined) {
    final i = communities.indexWhere((c) => c.id == id);
    communities[i] = communities[i].copyWith(isJoined: joined);
  }

  @override
  Future<void> join(String communityId) async => _setJoined(communityId, true);

  @override
  Future<void> leave(String communityId) async => _setJoined(communityId, false);

  @override
  Future<Paged<Post>> communityPosts(String communityId, {int page = 1}) async =>
      Paged(items: FakeFeedRepository().posts);

  String? lastMyPostsStatus;

  @override
  Future<Paged<Post>> myPosts(String? communityId, {int page = 1, String? status}) async {
    lastMyPostsStatus = status;
    return Paged(items: [
      for (final p in myPostsList)
        if ((communityId == null || p.communityId == communityId) && (status == null || p.status.name.toUpperCase() == status.replaceAll('_', '')))
          p,
    ]);
  }

  final edits = <(String, String, List<String>)>[];

  @override
  Future<Post> updatePost(
    String postId, {
    required String content,
    required PostType type,
    List<String> keepImages = const [],
    List<PickedImage> newImages = const [],
    String? keepVideo,
    PickedVideo? newVideo,
  }) async {
    edits.add((postId, content, keepImages));
    final i = myPostsList.indexWhere((p) => p.id == postId);
    final updated = myPostsList[i].copyWith(content: content, type: type, images: keepImages, status: PostStatus.pending);
    myPostsList[i] = updated;
    return updated;
  }

  final mine = <Community>[];
  final saved = <CommunityInput>[];

  @override
  Future<Paged<Community>> myCommunities({int page = 1}) async => Paged(items: List.of(mine));

  @override
  Future<Community> createCommunity(CommunityInput input) async {
    saved.add(input);
    final c = Community(id: 'new-c${saved.length}', name: input.name, description: input.description, status: 'PENDING');
    mine.insert(0, c);
    return c;
  }

  @override
  Future<Community> updateCommunity(String id, CommunityInput input) async {
    saved.add(input);
    return Community(id: id, name: input.name, description: input.description);
  }

  @override
  Future<void> deleteCommunity(String id) async => mine.removeWhere((c) => c.id == id);

  @override
  Future<Post> createPost({
    required String communityId,
    required String content,
    required PostType type,
    List<PickedImage> images = const [],
    PickedVideo? video,
  }) async {
    created.add((content: content, type: type, images: images.length));
    final post = Post(
      id: 'new-${created.length}',
      content: content,
      type: type,
      author: const PostAuthor(id: 'u1', userName: 'jo', displayName: 'Jo Kumar'),
      communityId: communityId,
      communityName: 'Chennai Tamils',
      createdAt: _now,
      status: PostStatus.pending,
    );
    myPostsList.insert(0, post);
    return post;
  }
}

class FakeApprovalRepository implements ApprovalRepository {
  final posts = [
    Post(
      id: 'pp1',
      content: 'Selling my bicycle, DM me',
      type: PostType.general,
      author: const PostAuthor(id: 'u3', userName: 'kavi', displayName: 'Kavi'),
      communityId: 'c1',
      communityName: 'Chennai Tamils',
      createdAt: _now,
      status: PostStatus.pending,
    ),
  ];
  final communities = [
    _community.copyWith(id: 'pc1', name: 'Madurai Runners', status: 'PENDING'),
    _community.copyWith(
      id: 'pc2',
      name: 'Coimbatore Cooks',
      status: 'NEEDS_INFO',
      rejectionReason: 'Add a cover image',
    ),
  ];
  final reviews = <(String, ReviewAction, String?)>[];

  @override
  Future<Paged<Post>> pendingPosts({int page = 1}) async =>
      Paged(items: List.of(posts), total: posts.length);

  @override
  Future<Paged<Community>> pendingCommunities({int page = 1}) async =>
      Paged(items: List.of(communities), total: communities.length);

  @override
  Future<void> reviewPost(String id, ReviewAction action, {String? reason}) async {
    reviews.add((id, action, reason));
    posts.removeWhere((p) => p.id == id);
  }

  @override
  Future<void> reviewCommunity(String id, ReviewAction action, {String? reason}) async =>
      reviews.add((id, action, reason));

  final listingReviews = <(ListingKind, String, ReviewAction, String?)>[];
  final studentReviews = <(String, bool, bool, String?)>[];

  @override
  Future<Paged<Listing>> pendingListings(ListingKind kind, {int page = 1}) async {
    final items = switch (kind) {
      ListingKind.jobs => <Listing>[const Job(id: 'pj1', title: 'Night Watchman', status: 'PENDING', companyName: 'Safe Co')],
      ListingKind.business => <Listing>[const Business(id: 'pb1', name: 'Kumar Bakery', status: 'PENDING')],
      ListingKind.events => <Listing>[Event(id: 'pe1', title: 'Diwali Night', status: 'PENDING', eventDate: DateTime(2026, 11, 1))],
    };
    final reviewed = {for (final r in listingReviews) r.$2};
    final left = [for (final i in items) if (!reviewed.contains(i.id)) i];
    return Paged(items: left, total: left.length);
  }

  @override
  Future<void> reviewListing(ListingKind kind, String id, ReviewAction action, {String? reason}) async =>
      listingReviews.add((kind, id, action, reason));

  @override
  Future<Paged<StudentQueueItem>> studentQueue({required bool mentors, int page = 1}) async => Paged(
        items: [
          if (mentors)
            const StudentQueueItem(userId: 'sm1', name: 'Divya', mentorBio: 'I help with visas', guidanceAreas: ['visa_preparation'])
          else
            const StudentQueueItem(userId: 'ss1', name: 'Arjun', course: 'MSc Data Science', university: 'Leeds'),
        ],
        total: 1,
      );

  @override
  Future<void> reviewStudent(String userId, {required bool mentor, required bool approve, String? reason}) async =>
      studentReviews.add((userId, mentor, approve, reason));

  @override
  Future<Uint8List> verificationDocument(String userId) async => Uint8List(0);
}

class FakeListingsRepository implements ListingsRepository {
  final saved = <String>{};
  final interested = <String>{};
  final queries = <(ListingKind, ListingQuery)>[];

  static final jobs = [
    Job(
      id: 'j1',
      ownerId: 'u1',
      title: 'Delivery Driver',
      companyName: 'Raja Travels',
      jobType: 'Full-time',
      workMode: 'On-site',
      city: 'Chennai',
      salaryMin: 20000,
      salaryMax: 30000,
      salaryCurrency: 'INR',
      description: 'Drive and deliver parcels across Chennai.',
      skills: const ['Driving'],
      contactPhone: '+919876543210',
      applicationUrl: 'https://example.com/apply',
      createdAt: _now,
    ),
    const Job(id: 'j2', title: 'Tamil Teacher', jobType: 'Part-time', workMode: 'Remote'),
  ];
  static const businesses = [
    Business(
      id: 'b1',
      name: 'Anna Stores',
      categoryName: 'Grocery',
      city: 'Madurai',
      phone: '+919800000000',
      hours: {'MON': DayHours(open: '09:00', close: '21:00')},
    ),
  ];
  static final events = [
    Event(id: 'e1', title: 'Pongal Meetup', eventDate: DateTime(2026, 10, 12), eventTime: '18:00', mode: 'Online', locationLink: 'https://meet.example.com'),
  ];

  List<Listing> _all(ListingKind kind) => switch (kind) {
        ListingKind.jobs => jobs,
        ListingKind.business => businesses,
        ListingKind.events => events,
      };

  Listing _withState(Listing l) {
    var out = l.withSaved(saved.contains(l.id));
    if (out is Job) out = out.copyWith(isInterested: interested.contains(l.id));
    return out;
  }

  @override
  Future<Paged<Listing>> list(ListingKind kind, ListingQuery query, {int page = 1}) async {
    queries.add((kind, query));
    final items = [
      for (final l in _all(kind))
        if (query.scope != ListingScope.mine &&
            (query.scope != ListingScope.saved || saved.contains(l.id)) &&
            (query.filters['jobType'] == null || (l is Job && l.jobType == query.filters['jobType'])))
          _withState(l),
    ];
    return Paged(items: items);
  }

  @override
  Future<Job> job(String id) async => _withState(jobs.firstWhere((j) => j.id == id)) as Job;

  @override
  Future<Business> business(String id) async =>
      _withState(businesses.firstWhere((b) => b.id == id)) as Business;

  @override
  Future<Event> event(String id) async => _withState(events.firstWhere((e) => e.id == id)) as Event;

  @override
  Future<List<Event>> relatedEvents(String id) async => [for (final e in events) if (e.id != id) e];

  @override
  Future<void> setSaved(ListingKind kind, String id, bool on) async => on ? saved.add(id) : saved.remove(id);

  @override
  Future<void> setJobInterest(String id, bool on) async => on ? interested.add(id) : interested.remove(id);

  final categoryWrites = <String>[];

  @override
  Future<void> saveCategory(ListingKind kind, Map<String, Object?> body, {String? id}) async =>
      categoryWrites.add('${id == null ? 'create' : 'update:$id'}:${body['name']}:${body['isActive']}');

  @override
  Future<void> deleteCategory(ListingKind kind, String id) async => categoryWrites.add('delete:$id');

  @override
  Future<List<ListingCategory>> categories(ListingKind kind, {bool activeOnly = true}) async => kind == ListingKind.events
      ? const [ListingCategory(id: 'ec1', name: 'Cultural')]
      : const [ListingCategory(id: 'k1', name: 'Grocery', count: 1)];

  final savedForms = <(ListingKind, String?, Map<String, Object?>, Map<String, List<PickedImage>>)>[];
  final deleted = <(ListingKind, String)>[];

  @override
  Future<Listing> save(
    ListingKind kind,
    Map<String, Object?> fields, {
    String? id,
    Map<String, List<PickedImage>> files = const {},
  }) async {
    savedForms.add((kind, id, fields, files));
    final newId = id ?? 'new-${kind.api}';
    return switch (kind) {
      ListingKind.jobs => Job(id: newId, title: '${fields['title']}', status: 'PENDING', ownerId: 'u1'),
      ListingKind.business => Business(id: newId, name: '${fields['name']}', status: 'PENDING', ownerId: 'u1'),
      ListingKind.events => Event(id: newId, title: '${fields['title']}', status: 'PENDING', ownerId: 'u1'),
    };
  }

  @override
  Future<void> delete(ListingKind kind, String id) async => deleted.add((kind, id));
}

class FakeProfileRepository implements ProfileRepository {
  ({String current, String next})? lastPasswordChange;

  FakeProfileRepository(AppUser user)
      : profile = UserProfile(
          id: user.id,
          userName: user.userName,
          displayName: user.displayName,
          role: user.role,
          email: user.email,
          country: user.country,
          bio: 'Proud Chennaiite',
          profileCompletion: 60,
          communityCount: 2,
        );

  UserProfile profile;
  bool? chatAllowedSet;
  @override
  Future<void> changePassword({required String currentPassword, required String newPassword}) async {
    lastPasswordChange = (current: currentPassword, next: newPassword);
  }

  @override
  Future<void> setChatAllowed(bool value) async => chatAllowedSet = value;
  bool? showPresenceSet;
  @override
  Future<void> setShowPresence(bool value) async => showPresenceSet = value;
  ProfileUpdate? lastUpdate;
  bool avatarSent = false;
  NotificationPreferences prefs = const NotificationPreferences(mutedTypes: {'COMMUNITY_POST'});
  final saved = [
    Post(
      id: 'sp1',
      content: 'A post I saved for later',
      type: PostType.general,
      author: const PostAuthor(id: 'u2', userName: 'priya', displayName: 'Priya S'),
      communityId: 'c1',
      communityName: 'Chennai Tamils',
      createdAt: _now,
      isSaved: true,
    ),
  ];

  @override
  Future<UserProfile> getProfile() async => profile;

  @override
  Future<UserProfile> updateProfile(ProfileUpdate update, {PickedImage? avatar}) async {
    lastUpdate = update;
    avatarSent = avatar != null;
    profile = UserProfile(
      id: profile.id,
      userName: profile.userName,
      displayName: update.displayName ?? profile.displayName,
      role: profile.role,
      email: profile.email,
      bio: update.bio,
      occupation: update.occupation,
      profileCompletion: 80,
    );
    return profile;
  }

  @override
  Future<Paged<Post>> savedPosts({int page = 1}) async => Paged(items: List.of(saved));

  @override
  Future<NotificationPreferences> getPreferences() async => prefs;

  @override
  Future<NotificationPreferences> setPreferences(NotificationPreferences p) async => prefs = p;

  bool accountDeleted = false;
  final blocked = <BlockedMember>[];

  @override
  Future<void> deleteAccount() async => accountDeleted = true;

  @override
  Future<List<BlockedMember>> blockedMembers() async => List.of(blocked);

  @override
  Future<void> blockMember(String userId) async =>
      blocked.add(BlockedMember(id: userId, userName: userId, displayName: userId));

  @override
  Future<void> unblockMember(String userId) async => blocked.removeWhere((m) => m.id == userId);
}

class FakeAdminToolsRepository implements AdminToolsRepository {
  final people = [
    AdminUser(id: 'u2', userName: 'priya', displayName: 'Priya S', role: 'USER', email: 'priya@x.com', createdAt: _now),
    const AdminUser(id: 'u3', userName: 'kavi', displayName: 'Kavi', role: 'USER', isBlocked: true),
    const AdminUser(id: 'a1', userName: 'boss', displayName: 'Meena Admin', role: 'ADMIN'),
  ];
  final calls = <String>[];

  Map<String, String> lastUserFilters = const {};

  @override
  Future<Paged<AdminUser>> users({int page = 1, String? search, String? status, Map<String, String> filters = const {}}) async {
    lastUserFilters = filters;
    calls.add('users:${search ?? ''}:${status ?? ''}');
    return Paged(items: [
      for (final u in people)
        if ((status != 'blocked' || u.isBlocked) &&
            (search == null || search.isEmpty || u.name.toLowerCase().contains(search.toLowerCase())))
          u,
    ]);
  }

  @override
  Future<void> setBlocked(String userId, bool blocked) async => calls.add('block:$userId:$blocked');

  @override
  Future<void> setTrusted(String userId, bool trusted) async => calls.add('trust:$userId:$trusted');

  @override
  Future<void> setRole(String userId, String role) async => calls.add('role:$userId:$role');

  @override
  Future<({List<int> bytes, int count})> exportUsersCsv() async {
    calls.add('export');
    return (bytes: 'ID,Name'.codeUnits, count: people.length);
  }

  @override
  Future<int> broadcast({required String type, required String message, String? role, String? userId}) async {
    calls.add('broadcast:$type:${userId ?? role ?? 'all'}:$message');
    return userId != null ? 1 : 3;
  }

  final queries = <Map<String, Object>>[];

  @override
  Future<Paged<Community>> communities({int page = 1, AdminCommunityQuery query = const AdminCommunityQuery()}) async {
    final q = query.toQuery();
    queries.add(q);
    calls.add('communities:${q['approvalStatus'] ?? q['status'] ?? ''}');
    return Paged(items: [
      _community.copyWith(status: 'APPROVED', isDefault: true, modes: const ['HELP', 'ENQUIRE']),
      _community.copyWith(id: 'c3', name: 'Salem Startups', status: 'PENDING'),
      _community.copyWith(id: 'c4', name: 'Trichy Old Boys', status: 'APPROVED', isActive: false),
    ].where((c) => switch (q['approvalStatus'] ?? q['status']) {
          'PENDING,NEEDS_INFO' => c.status == 'PENDING' || c.status == 'NEEDS_INFO',
          'inactive' => !c.isActive && c.status == 'APPROVED',
          'active' => c.isActive && c.status == 'APPROVED',
          _ => true,
        }).toList());
  }

  @override
  Future<CommunityStats> communityStats() async =>
      (total: 3, global: 1, private: 2, isDefault: 1, totalMembers: 123, pending: 1);

  @override
  Future<AdminUserDetail> userDetail(String userId) async => AdminUserDetail(
        user: people.firstWhere((u) => u.id == userId),
        occupation: 'Engineer',
        posts: 4,
        comments: 7,
        communities: 2,
        lastActiveAt: _now,
      );

  @override
  Future<List<AuditLogEntry>> userActivity(String userId) async => (await auditLogs()).items;

  @override
  Future<AdminUser> createUser(NewUserInput input) async {
    calls.add('create:${input.userName}:${input.email ?? ''}');
    return AdminUser(id: 'new', userName: input.userName, displayName: input.displayName, role: 'USER');
  }

  @override
  Future<void> resetPassword(String userId, String newPassword) async => calls.add('reset:$userId:$newPassword');

  @override
  Future<void> deleteUser(String userId) async => calls.add('delete:$userId');

  Map<String, String> lastAuditFilters = const {};

  @override
  Future<AuditFacets> auditFacets() async => (
        actions: const ['USER_BLOCKED', 'POST_APPROVED'],
        resources: const ['users', 'posts'],
        actors: const [AuditActor(id: 'a1', displayName: 'Meena Admin')],
      );

  ({String? from, String? to, String granularity})? lastAnalytics;

  @override
  Future<AnalyticsOverview> analytics({String? from, String? to, String granularity = 'daily'}) async {
    lastAnalytics = (from: from, to: to, granularity: granularity);
    const s = (labels: ['2026-10-01', '2026-10-02'], data: [3, 5]);
    return const AnalyticsOverview(
      userGrowth: s,
      jobsPosted: s,
      businessRegistered: s,
      posts: s,
      comments: s,
      reactions: s,
      activeToday: 12,
      activeWeek: 40,
      activeMonth: 90,
      countries: [(country: 'India', count: 30), (country: 'France', count: 4)],
      jobsActive: 6,
      jobsInactive: 2,
      businessVerified: 3,
      businessActive: 5,
      businessTotal: 7,
      retentionRate: 42.5,
      retentionEligible: 20,
      retentionReturned: 9,
    );
  }

  @override
  Future<Paged<AuditLogEntry>> auditLogs({int page = 1, Map<String, String> filters = const {}}) async {
    lastAuditFilters = filters;
    return Paged(items: [
      AuditLogEntry(
        id: 'l1',
        action: 'USER_BLOCKED',
        resource: 'users',
        metadata: const {'targetUser': 'kavi'},
        createdAt: _now,
        actor: const AuditActor(id: 'a1', displayName: 'Meena Admin'),
      ),
    ]);
  }
}

class FakeStudentConnectRepository implements StudentConnectRepository {
  StudentProfile? mine;
  final savedIds = <String>{};
  final sentTo = <String>[];
  final responses = <(String, bool)>[];
  var received = [
    const StudentRequest(id: 'r1', otherUserId: 's2', firstName: 'Anbu', message: 'Can you help with my visa?', status: 'pending'),
  ];

  static const people = [
    StudentProfile(
      userId: 's1',
      firstName: 'Divya',
      universityName: 'University of Toronto',
      course: 'Computer Science',
      countryName: 'Canada',
      verified: true,
      isMentor: true,
      mentorBio: 'Happy to help with applications.',
      guidanceAreas: ['visa_preparation'],
    ),
    StudentProfile(userId: 's2', firstName: 'Anbu', course: 'MBA', countryName: 'UK'),
  ];

  @override
  Future<StudentProfile?> me() async => mine;

  Map<String, String> lastSearchFilters = const {};

  @override
  Future<Paged<StudentProfile>> search({
    int page = 1,
    String? q,
    bool mentorOnly = false,
    bool verifiedOnly = false,
    Map<String, String> filters = const {},
  }) async {
    lastSearchFilters = filters;
    return Paged(items: [
      for (final p in people)
        if (!mentorOnly || p.isMentor) p.withSaved(savedIds.contains(p.userId)),
    ]);
  }

  @override
  Future<StudentProfile> profile(String userId) async =>
      people.firstWhere((p) => p.userId == userId).withSaved(savedIds.contains(userId));

  @override
  Future<bool> toggleSaved(String userId) async => savedIds.remove(userId) ? false : savedIds.add(userId);

  @override
  Future<List<StudentProfile>> saved() async => [for (final p in people) if (savedIds.contains(p.userId)) p.withSaved(true)];

  @override
  Future<void> requestConnection(String toUserId, String message) async {
    if (mine == null) {
      throw const ApiException(message: 'Profile required', statusCode: 403, code: 'STUDENT_PROFILE_REQUIRED');
    }
    sentTo.add(toUserId);
  }

  @override
  Future<StudentRequests> requests() async => (received: received, sent: const <StudentRequest>[]);

  @override
  Future<void> respond(String requestId, {required bool accept}) async {
    responses.add((requestId, accept));
    received = const [];
  }

  StudentConnectConfig cfg = const StudentConnectConfig(
    chatEnabled: true,
    guidanceGroups: {'visa_preparation': ['visa_preparation', 'pre_departure']},
  );
  final registered = <Map<String, Object?>>[];
  final mentorBodies = <Map<String, Object?>>[];

  @override
  Future<StudentConnectConfig> config() async => cfg;

  @override
  Future<StudentProfile> register(Map<String, Object?> body) async {
    registered.add(body);
    return mine = StudentProfile(userId: 'u1', firstName: '${body['firstName']}', raw: body.cast<String, dynamic>());
  }

  @override
  Future<StudentProfile> updateMe(Map<String, Object?> body) async {
    registered.add(body);
    return mine!;
  }

  @override
  Future<String> uploadDocument(String filename, List<int> bytes, String mime) async => 'doc.png';

  @override
  Future<StudentProfile> applyMentor(Map<String, Object?> body) async {
    mentorBodies.add(body);
    return mine!;
  }

  @override
  Future<StudentProfile> updateMentor(Map<String, Object?> body) async {
    mentorBodies.add(body);
    return mine!;
  }

  final reportedUsers = <(String, String)>[];
  final blocked = <String>[];

  @override
  Future<void> reportUser(String userId, String reason, {String? messageId}) async =>
      reportedUsers.add((userId, reason));

  @override
  Future<void> blockUser(String userId) async => blocked.add(userId);

  @override
  Future<List<StudentConnection>> connections() async =>
      [for (final (id, ok) in responses) if (ok && id == 'r1') const StudentConnection(otherUserId: 's2', firstName: 'Anbu')];
}

class FakeReferenceRepository extends ReferenceRepository {
  FakeReferenceRepository() : super(Dio());

  final uploads = <String>[];

  @override
  Future<List<RefItem>> states(int countryId) async => const [RefItem('7', 'Tamil Nadu')];

  @override
  Future<List<RefItem>> cities(int stateId) async => const [RefItem('70', 'Chennai')];

  @override
  Future<List<RefItem>> interests() async => const [RefItem('3', 'Sports'), RefItem('4', 'Culture')];

  @override
  Future<String> uploadImage({required String folder, required String filename, required List<int> bytes, String subtype = 'jpeg'}) async {
    uploads.add(filename);
    return '/uploads/$folder/$filename';
  }
}

class FakeAdminStudentsRepository extends AdminStudentsRepository {
  FakeAdminStudentsRepository() : super(Dio());

  final actions = <String>[];

  @override
  Future<StudentStats> stats() async => (
        total: 2,
        verified: 1,
        pending: 1,
        needsInfo: 0,
        mentors: 1,
        pendingMentors: 0,
        openReports: 1,
        inactive: 0,
        connections: 3,
        pendingRequests: 1,
        chatThreads: 2,
        topCountries: const [(name: 'United Kingdom', count: 2)],
        studyLevels: const [(name: "Master's", count: 2)],
      );

  Map<String, String> lastFilters = const {};

  @override
  Future<Paged<AdminStudent>> profiles({int page = 1, String? search, String? status, Map<String, String> filters = const {}}) async {
    lastFilters = filters;
    return Paged(items: [
      const AdminStudent(userId: 's1', name: 'Divya', status: 'verified', mentorStatus: 'verified', course: 'CS'),
      const AdminStudent(userId: 's2', name: 'Anbu', status: 'pending'),
    ].where((s) => status == null || s.status == status).toList());
  }

  @override
  Future<AdminStudentDetail> student(String userId) async => AdminStudentDetail(
        summary: AdminStudent(userId: userId, name: 'Divya', status: 'verified', mentorStatus: 'verified', email: 'divya@x.com'),
        profile: StudentProfile(userId: userId, firstName: 'Divya', course: 'CS', studyLevel: "Master's", languages: const ['Tamil']),
        userName: 'divya',
        connections: 3,
        reportsReceived: 1,
      );

  @override
  Future<List<ModerationMessage>> threadMessages(String threadId) async => [
        (id: 'm1', senderUserId: 's1', text: 'Hello there', createdAt: null),
        (id: 'm2', senderUserId: 's2', text: 'Buy now!!', createdAt: null),
      ];

  @override
  Future<void> setActive(String userId, bool active) async => actions.add('active:$userId:$active');

  @override
  Future<void> revokeVerification(String userId, String reason) async => actions.add('revoke:$userId:$reason');

  @override
  Future<void> revokeMentor(String userId, String reason) async => actions.add('revoke-mentor:$userId:$reason');

  @override
  Future<Paged<StudentReport>> reports({int page = 1, String? status}) async => const Paged(items: [
        StudentReport(
          id: 'r1',
          reason: 'spam',
          status: 'open',
          reporter: 'Divya',
          reporterId: 's1',
          target: 'Anbu',
          targetUserId: 's2',
          messagePreview: 'Buy now!!',
          messageThreadId: 't1',
        ),
      ]);

  @override
  Future<void> resolveReport(String id, {required bool dismiss, String? note, bool deactivateTarget = false}) async =>
      actions.add('report:$id:$dismiss:$deactivateTarget');
}

class FakeFollowRepository implements FollowRepository {
  final calls = <String>[];
  final followingIds = <String>{};
  final pendingRequests = <String>{};

  @override
  Future<FollowActionResult> follow(String userId) async {
    calls.add('follow:$userId');
    followingIds.add(userId);
    return FollowActionResult(followStatus: 'ACCEPTED', followers: 1, following: followingIds.length);
  }

  @override
  Future<FollowActionResult> unfollow(String userId) async {
    calls.add('unfollow:$userId');
    followingIds.remove(userId);
    return FollowActionResult(followStatus: 'NONE', followers: 0, following: followingIds.length);
  }

  @override
  Future<void> removeFollower(String userId) async => calls.add('removeFollower:$userId');

  @override
  Future<Paged<FollowListItem>> followers(String userId, {int page = 1, String? search}) async =>
      const Paged(items: []);

  @override
  Future<Paged<FollowListItem>> following(String userId, {int page = 1, String? search}) async =>
      const Paged(items: []);

  @override
  Future<Paged<FollowListItem>> requests({int page = 1}) async => Paged(
        items: pendingRequests.map((id) => FollowListItem(id: id, userName: id, displayName: id)).toList(),
      );

  @override
  Future<FollowActionResult> acceptRequest(String userId) async {
    calls.add('accept:$userId');
    pendingRequests.remove(userId);
    return const FollowActionResult(followStatus: 'ACCEPTED', followers: 1, following: 0);
  }

  @override
  Future<void> rejectRequest(String userId) async {
    calls.add('reject:$userId');
    pendingRequests.remove(userId);
  }

  @override
  Future<bool> setPrivateAccount(bool isPrivate) async {
    calls.add('privacy:$isPrivate');
    return isPrivate;
  }
}

/// Provider overrides for a signed-in app backed entirely by fakes.
List<Override> signedInOverrides(
  AppUser user, {
  FakeFeedRepository? feed,
  FakeHomeRepository? home,
  FakeAdminDashboardRepository? admin,
  FakeNotificationsRepository? notifications,
  FakeCommunityRepository? communities,
  FakeApprovalRepository? approval,
  FakeListingsRepository? listings,
  FakeProfileRepository? profile,
  FakeAdminToolsRepository? adminTools,
  FakeStudentConnectRepository? studentConnect,
  FakeChatRepository? chat,
  FakeReferenceRepository? reference,
  FakeAdminStudentsRepository? adminStudents,
  FakeAdminReelsRepository? adminReels,
  FakeAdminReportsRepository? adminReports,
  FakeFollowRepository? follows,
}) {
  final chatRepo = chat ?? FakeChatRepository();
  return [
      authControllerProvider.overrideWith(() => FakeAuthController(user)),
      feedRepositoryProvider.overrideWithValue(feed ?? FakeFeedRepository()),
      homeRepositoryProvider.overrideWithValue(home ?? FakeHomeRepository()),
      adminDashboardRepositoryProvider.overrideWithValue(admin ?? FakeAdminDashboardRepository()),
      notificationsRepositoryProvider.overrideWithValue(notifications ?? FakeNotificationsRepository()),
      communityRepositoryProvider.overrideWithValue(communities ?? FakeCommunityRepository()),
      approvalRepositoryProvider.overrideWithValue(approval ?? FakeApprovalRepository()),
      listingsRepositoryProvider.overrideWithValue(listings ?? FakeListingsRepository()),
      profileRepositoryProvider.overrideWithValue(profile ?? FakeProfileRepository(user)),
      adminToolsRepositoryProvider.overrideWithValue(adminTools ?? FakeAdminToolsRepository()),
      studentConnectRepositoryProvider.overrideWithValue(studentConnect ?? FakeStudentConnectRepository()),
      chatRepositoryProvider.overrideWithValue(chatRepo),
      chatSocketProvider.overrideWithValue(FakeChatSocket(chatRepo)),
      referenceRepositoryProvider.overrideWithValue(reference ?? FakeReferenceRepository()),
      adminStudentsRepositoryProvider.overrideWithValue(adminStudents ?? FakeAdminStudentsRepository()),
      adminReelsRepositoryProvider.overrideWithValue(adminReels ?? FakeAdminReelsRepository()),
      adminReportsRepositoryProvider.overrideWithValue(adminReports ?? FakeAdminReportsRepository()),
      followRepositoryProvider.overrideWithValue(follows ?? FakeFollowRepository()),
      countriesProvider.overrideWith((ref) async => const [
            Country(id: 99, name: 'India', iso2: 'IN', dialCode: '+91', flagEmoji: ''),
          ]),
    ];
}


class FakeChatRepository implements ChatRepository {
  @override
  Future<bool> isEnabled() async => true;

  final sentMessages = <String>[];
  final sentClientIds = <String?>[];
  final sentReels = <String>[];
  var chat = <ChatMessage>[
    const ChatMessage(id: 'm1', conversationId: 't1', senderId: 's2', text: 'Vanakkam! How can I help?'),
  ];

  @override
  Future<List<ChatConversation>> conversations({String? before}) async => before != null ? [] : [
        ChatConversation(id: 't1', otherUserId: 's2', otherName: 'Anbu', lastMessage: chat.last.text, unread: 1),
      ];

  var incomingRequests = <ChatConversation>[];
  final answeredRequests = <String>[];

  @override
  Future<List<ChatConversation>> requests() async => List.of(incomingRequests);

  @override
  Future<int> requestCount() async => incomingRequests.length;

  @override
  Future<void> acceptRequest(String conversationId) async => answeredRequests.add('accept:$conversationId');

  @override
  Future<void> declineRequest(String conversationId) async => answeredRequests.add('decline:$conversationId');

  @override
  Future<void> blockFromChat(String conversationId) async => answeredRequests.add('block:$conversationId');

  @override
  Future<void> unblockFromChat(String conversationId) async => answeredRequests.add('unblock:$conversationId');

  @override
  Future<ChatConversation> start(String otherUserId, {String contextType = 'direct'}) async =>
      ChatConversation(id: 't1', otherUserId: otherUserId, otherName: 'Anbu');

  @override
  Future<List<ChatMessage>> messages(String conversationId, {String? before, String? beforeId, String? afterId, int? limit}) async => List.of(chat);

  @override
  Future<ChatConversation> conversation(String id) async =>
      ChatConversation(id: id, otherUserId: 's2', otherName: 'Anbu', online: true);

  @override
  Future<ChatMessage> edit(String conversationId, String messageId, String text) async {
    final m = ChatMessage(id: messageId, conversationId: conversationId, senderId: 'u1', text: text, editedAt: DateTime.now());
    chat = [for (final x in chat) x.id == messageId ? m : x];
    return m;
  }

  @override
  Future<ChatMessage> delete(String conversationId, String messageId) async {
    final m = ChatMessage(id: messageId, conversationId: conversationId, senderId: 'u1', text: '', deletedAt: DateTime.now());
    chat = [for (final x in chat) x.id == messageId ? m : x];
    return m;
  }

  final uploadedPhotos = <String>[];

  @override
  Future<String> uploadPhoto(List<int> bytes, String filename, {String subtype = 'jpeg'}) async {
    uploadedPhotos.add(filename);
    return '/uploads/chat/$filename';
  }

  @override
  Future<String> attachmentUrl(String messageId) async => '/api/chat/attachments/$messageId?token=fresh';

  @override
  Future<ChatAttachment> uploadChatFile({
    String? path,
    List<int>? bytes,
    required String filename,
    required String mime,
    void Function(int sent, int total)? onProgress,
  }) async =>
      ChatAttachment(
        url: 'chat-private/$filename',
        name: filename,
        type: mime.startsWith('video/') ? 'video' : 'file',
        mime: mime,
      );

  @override
  Future<List<ChatContact>> searchMembers(String query) async =>
      [const ChatContact(id: 's3', name: 'Kavya Raman', subtitle: 'Designer')];

  @override
  Future<List<ChatContact>> suggestions({int limit = 12}) async =>
      [const ChatContact(id: 's4', name: 'Meena', sharedCommunities: 2, online: true)];

  final forwarded = <(String, List<String>)>[];
  @override
  Future<List<ForwardResult>> forward(String messageId, List<String> conversationIds) async {
    forwarded.add((messageId, conversationIds));
    return [for (final id in conversationIds) ForwardResult(conversationId: id, status: 'sent')];
  }

  @override
  Future<ChatMessage> send(String conversationId, String text, {String? reelId, ChatAttachment? attachment, String? clientId}) async {
    sentMessages.add(text);
    sentClientIds.add(clientId);
    if (reelId != null) sentReels.add(reelId);
    final m = ChatMessage(
      id: 'm${chat.length + 1}',
      conversationId: conversationId,
      senderId: 'u1',
      text: text,
      attachment: attachment,
    );
    chat = [...chat, m];
    return m;
  }

  @override
  Future<void> markRead(String conversationId) async {}

  final mutedCalls = <bool>[];
  final hidden = <String>[];
  final reportedMessages = <String>[];

  @override
  Future<void> setMuted(String conversationId, {required bool muted}) async => mutedCalls.add(muted);

  @override
  Future<void> hideConversation(String conversationId) async => hidden.add(conversationId);

  @override
  Future<void> reportMessage(String messageId, String reason, {String? details}) async => reportedMessages.add('$messageId:$reason');

  @override
  Future<int> unreadCount() async => 1;

  @override
  Future<void> registerDevice(String token, String platform) async {}

  @override
  Future<void> unregisterDevice(String token) async {}
}

/// Offline socket: never connects, so sends go through the repository (REST) path.
class FakeChatSocket extends ChatSocket {
  FakeChatSocket(ChatRepository repo)
      : super(const AppConfig(apiBaseUrl: 'http://localhost/api', environment: AppEnvironment.dev), TokenStorage(), repo);

  @override
  void connect() {}

  @override
  void disconnect() {}
}
