import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/features/approval/data/approval_repository_impl.dart';
import 'package:tamilya/features/approval/domain/approval_repository.dart';
import 'package:tamilya/features/feed/domain/entities/post.dart';
import 'package:tamilya/features/listings/domain/listing.dart';

import '../../helpers/api_harness.dart';
import '../../helpers/fixtures.dart';

void main() {
  late ApiHarness api;
  late ApprovalRepositoryImpl repo;

  setUpAll(() => registerFallbackValue(RequestOptions()));

  setUp(() async {
    api = ApiHarness();
    await api.signIn();
    repo = ApprovalRepositoryImpl(api.dio);
  });

  test('pending posts and communities', () async {
    api
      ..on('GET /posts/pending', [(200, paged([{...postJson(), 'status': 'PENDING'}]))])
      ..on('GET /communities/pending', [
        (200, paged([
          {'id': 'c5', 'name': 'Madurai Runners', 'status': 'NEEDS_INFO', 'rejection_reason': 'Add an image',
            'is_private': true, 'createdBy': {'id': 'u3', 'userName': 'kavi', 'displayName': 'Kavi'},
            'createdAt': '2026-10-07T10:00:00.000Z'},
        ])),
      ]);

    final posts = await repo.pendingPosts();
    expect(posts.items.single.status, PostStatus.pending);
    expect(posts.total, 1);

    final c = (await repo.pendingCommunities()).items.single;
    expect(c.needsInfo, isTrue);
    expect(c.rejectionReason, 'Add an image');
    expect(c.createdByName, 'Kavi');
  });

  test('review actions hit the right routes with the right bodies', () async {
    api
      ..on('PUT /posts/p1/approve', [(200, {})])
      ..on('PUT /posts/p1/reject', [(200, {})])
      ..on('PUT /posts/p1/request-more-info', [(200, {})])
      ..on('PUT /communities/c1/reject', [(200, {})]);

    await repo.reviewPost('p1', ReviewAction.approve, reason: 'ignored');
    await repo.reviewPost('p1', ReviewAction.reject, reason: '  ');
    await repo.reviewPost('p1', ReviewAction.requestInfo, reason: ' Add a photo ');
    await repo.reviewCommunity('c1', ReviewAction.reject, reason: 'Duplicate');

    expect(api.requests.map((r) => r.data), [
      null,
      null, // empty optional reason is omitted
      {'reason': 'Add a photo'},
      {'reason': 'Duplicate'},
    ]);
  });

  test('listing and student queues', () async {
    api
      ..on('GET /jobs/pending', [(200, paged([{'id': 'j1', 'title': 'Cook', 'status': 'PENDING'}]))])
      ..on('PUT /events/e1/reject', [(200, {})])
      ..on('GET /student-connect/verification-queue', [
        (200, paged([
          {'userId': 's1', 'displayName': 'Arjun', 'firstName': 'Arjun', 'course': 'MSc', 'status': 'NEEDS_INFO',
            'lastRejectionReason': 'Upload ID', 'verificationDocument': {'name': 'id.png', 'mimeType': 'image/png'}},
        ])),
      ])
      ..on('POST /student-connect/verification-queue/s1/request-info', [(200, {'message': 'ok'})])
      ..on('POST /student-connect/verification-queue/s1/approve-mentor', [(200, {'message': 'ok'})]);

    final jobs = await repo.pendingListings(ListingKind.jobs);
    expect(jobs.items.single.status, 'PENDING');
    await repo.reviewListing(ListingKind.events, 'e1', ReviewAction.reject, reason: 'Spam');
    expect(api.requests.last.data, {'reason': 'Spam'});

    final s = (await repo.studentQueue(mentors: false)).items.single;
    expect(api.requests.last.queryParameters['type'], 'student');
    expect(s.needsInfo, isTrue);
    expect(s.documentIsImage, isTrue);

    await repo.reviewStudent('s1', mentor: false, approve: false, reason: 'Upload ID');
    expect(api.requests.last.data, {'reason': 'Upload ID'});
    await repo.reviewStudent('s1', mentor: true, approve: true);
    expect(api.requests.last.path, '/student-connect/verification-queue/s1/approve-mentor');
  });
}
