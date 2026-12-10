import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../domain/entities/post.dart';
import '../../domain/repositories/feed_repository.dart';
import '../datasources/feed_remote_data_source.dart';

class FeedRepositoryImpl implements FeedRepository {
  FeedRepositoryImpl(this._remote);

  final FeedRemoteDataSource _remote;

  @override
  Future<List<Post>> getJoinedFeed({int limit = 20}) async {
    final dtos = await _remote.joinedPosts(limit: limit);
    return dtos.map((d) => d.toEntity()).toList();
  }

  @override
  Future<List<Post>> getMemberPosts(String userId, {bool mediaOnly = false, int page = 1, int limit = 18}) async {
    final dtos = await _remote.memberPosts(userId, mediaOnly: mediaOnly, page: page, limit: limit);
    return dtos.map((d) => d.toEntity()).toList();
  }

  @override
  Future<Post> getPost(String postId) async => (await _remote.post(postId)).toEntity();

  @override
  Future<void> deletePost(String postId) => _remote.deletePost(postId);

  @override
  Future<int> like(String postId) => _remote.like(postId);

  @override
  Future<int> unlike(String postId) => _remote.unlike(postId);

  @override
  Future<void> save(String postId) => _remote.save(postId);

  @override
  Future<void> unsave(String postId) => _remote.unsave(postId);

  @override
  Future<List<PostComment>> getComments(String postId, {int page = 1, int limit = 20}) async {
    final dtos = await _remote.comments(postId, page: page, limit: limit);
    return dtos.map((d) => d.toEntity()).toList();
  }

  @override
  Future<void> reportPost(String postId, String? reason) => _remote.reportPost(postId, reason);

  @override
  Future<void> deleteComment(String commentId) => _remote.deleteComment(commentId);

  @override
  Future<PostComment> addComment(String postId, String content) async =>
      (await _remote.addComment(postId, content)).toEntity();
}

final feedRepositoryProvider = Provider<FeedRepository>((ref) {
  return FeedRepositoryImpl(FeedRemoteDataSource(ref.watch(dioProvider)));
});
