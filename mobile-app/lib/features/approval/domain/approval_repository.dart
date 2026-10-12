import 'dart:typed_data';

import '../../../core/network/json_utils.dart';
import '../../community/domain/entities/community.dart';
import '../../feed/domain/entities/post.dart';
import '../../listings/domain/listing.dart';

/// Admin moderation actions (same names as the backend routes).
enum ReviewAction {
  approve('approve'),
  reject('reject'),
  requestInfo('request-more-info');

  const ReviewAction(this.path);
  final String path;
}

/// A student waiting for verification, or a verified student applying to
/// mentor (`GET /student-connect/verification-queue`).
class StudentQueueItem {
  const StudentQueueItem({
    required this.userId,
    required this.name,
    this.email,
    this.avatar,
    this.university,
    this.course,
    this.studyLevel,
    this.yearOfStudy,
    this.country,
    this.city,
    this.shortIntro,
    this.mentorBio,
    this.guidanceAreas = const [],
    this.languages = const [],
    this.needsInfo = false,
    this.reason,
    this.documentName,
    this.documentMime,
    this.createdAt,
  });

  final String userId, name;
  final String? email, avatar, university, course, studyLevel, yearOfStudy, country, city;
  final String? shortIntro, mentorBio;
  final List<String> guidanceAreas, languages;

  /// Sent back to the student; read-only until they update their profile.
  final bool needsInfo;
  final String? reason;

  /// Uploaded student ID / enrolment letter, when there is one.
  final String? documentName, documentMime;
  final DateTime? createdAt;

  bool get documentIsImage => documentMime?.startsWith('image/') ?? false;
}

/// Admin approval queues. Every method throws `ApiException`.
abstract interface class ApprovalRepository {
  Future<Paged<Post>> pendingPosts({int page = 1});

  /// PENDING and NEEDS_INFO communities (the latter are read-only).
  Future<Paged<Community>> pendingCommunities({int page = 1});

  /// Pending jobs, businesses or events.
  Future<Paged<Listing>> pendingListings(ListingKind kind, {int page = 1});

  /// [reason] is sent for reject (when non-empty) and request-more-info.
  Future<void> reviewPost(String id, ReviewAction action, {String? reason});

  Future<void> reviewCommunity(String id, ReviewAction action, {String? reason});

  /// Note: rejecting a job or business deletes it; a rejected event is kept.
  Future<void> reviewListing(ListingKind kind, String id, ReviewAction action, {String? reason});

  /// [mentors] picks the mentor-application queue instead of verification.
  Future<Paged<StudentQueueItem>> studentQueue({required bool mentors, int page = 1});

  /// Approve, or (with a required [reason]) request info / reject a mentor.
  Future<void> reviewStudent(String userId, {required bool mentor, required bool approve, String? reason});

  /// The uploaded verification document's bytes (owner/admin only).
  Future<Uint8List> verificationDocument(String userId);
}
