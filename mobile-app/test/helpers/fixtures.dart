// JSON bodies shaped like the real backend responses.

Map<String, dynamic> postJson({
  String id = 'p1',
  String type = 'GENERAL',
  String content = 'Hello community',
  int likes = 0,
  int comments = 0,
  bool isLiked = false,
  bool isSaved = false,
  String createdAt = '2026-10-07T10:00:00.000Z',
}) =>
    {
      'id': id,
      'content': content,
      'images': <String>[],
      'video': null,
      'type': type,
      'status': 'APPROVED',
      'rejectionReason': null,
      'communityId': 'c1',
      'userId': 'u2',
      'createdAt': createdAt,
      'updatedAt': createdAt,
      'user': {
        'id': 'u2',
        'userName': 'priya',
        'displayName': 'Priya S',
        'avatar': null,
        'isTrusted': true,
        'isBlocked': false,
      },
      'community': {'id': 'c1', 'name': 'Chennai Tamils', 'image': null},
      '_count': {'comments': comments, 'likes': likes},
      'isLiked': isLiked,
      'isSaved': isSaved,
    };

Map<String, dynamic> paged(List<Object?> data) => {
      'data': data,
      'total': data.length,
      'page': 1,
      'limit': 20,
      'totalPages': 1,
    };

const userStatsJson = {
  'joinedCommunities': 3,
  'userPosts': 7,
  'userBusinesses': 1,
  'userEvents': 2,
  'userJobs': 4,
};

Map<String, dynamic> adminStatsJson({int pendingPosts = 2}) => {
      'totalUsers': 120,
      'totalCommunities': 14,
      'totalPosts': 300,
      'pendingPosts': pendingPosts,
      'totalBusinesses': 25,
      'totalEvents': 9,
      'totalJobs': 11,
      'blockedUsers': 1,
      'pendingUserVerification': 0,
      'pendingBusinessVerification': 1,
      'pendingJobApproval': 0,
      'pendingCommunityApproval': 3,
      'totalStudents': 6,
      'pendingEventApproval': 0,
      'activeToday': 17,
      'activeWeek': 40,
      'activeMonth': 60,
      'pendingStudentVerification': 0,
      'reportsToReview': 0,
      'communityEmergencyRequests': 0,
      'recentActivity': [
        {
          'type': 'user',
          'userName': 'Arun',
          'message': 'New user registered: Arun',
          'createdAt': '2026-10-07T09:00:00.000Z',
        },
        {
          'type': 'job',
          'userName': 'Priya',
          'message': 'New job: "Driver" by Priya',
          'createdAt': '2026-10-06T09:00:00.000Z',
        },
      ],
      'newestUsers': [
        {'id': 'n1', 'displayName': 'Arun K', 'userName': 'arun', 'createdAt': '2026-10-07T09:00:00.000Z'},
      ],
    };
