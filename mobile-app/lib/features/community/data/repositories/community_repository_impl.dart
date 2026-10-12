import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/network/json_utils.dart';
import '../../../feed/domain/entities/post.dart';
import '../../domain/entities/community.dart';
import '../../domain/repositories/community_repository.dart';
import '../datasources/community_remote_data_source.dart';

class CommunityRepositoryImpl implements CommunityRepository {
  CommunityRepositoryImpl(this._remote);

  final CommunityRemoteDataSource _remote;

  @override
  Future<Paged<Community>> list({
    int page = 1,
    String? search,
    bool joinedOnly = false,
    Map<String, String> filters = const {},
  }) async =>
      (await _remote.list(page: page, search: search?.trim(), joinedOnly: joinedOnly, filters: filters))
          .map((d) => d.toEntity());

  @override
  Future<Community> getCommunity(String id) async => (await _remote.community(id)).toEntity();

  @override
  Future<Paged<CommunityMember>> members(String communityId, {int page = 1}) async =>
      (await _remote.members(communityId, page: page)).map((d) => d.toEntity());

  @override
  Future<void> join(String communityId) => _remote.join(communityId);

  @override
  Future<void> leave(String communityId) => _remote.leave(communityId);

  @override
  Future<Paged<Post>> communityPosts(String communityId, {int page = 1}) async =>
      (await _remote.posts(communityId, page: page)).map((d) => d.toEntity());

  @override
  Future<Paged<Post>> myPosts(String? communityId, {int page = 1, String? status}) async =>
      (await _remote.posts(communityId, page: page, mine: true, status: status)).map((d) => d.toEntity());

  @override
  Future<Paged<Community>> myCommunities({int page = 1}) async =>
      (await _remote.created(page: page)).map((d) => d.toEntity());

  @override
  Future<Community> createCommunity(CommunityInput input) async =>
      (await _remote.saveCommunity(input.toJson())).toEntity();

  @override
  Future<Community> updateCommunity(String id, CommunityInput input) async =>
      (await _remote.saveCommunity(input.toJson(), id: id)).toEntity();

  @override
  Future<void> deleteCommunity(String id) => _remote.deleteCommunity(id);

  @override
  Future<Post> createPost({
    required String communityId,
    required String content,
    required PostType type,
    List<PickedImage> images = const [],
    PickedVideo? video,
  }) async =>
      (await _remote.createPost(
        communityId: communityId,
        content: content.trim(),
        type: type.name.toUpperCase(),
        images: images,
        video: video,
      ))
          .toEntity();

  @override
  Future<Post> updatePost(
    String postId, {
    required String content,
    required PostType type,
    List<String> keepImages = const [],
    List<PickedImage> newImages = const [],
    String? keepVideo,
    PickedVideo? newVideo,
  }) async =>
      (await _remote.updatePost(
        postId,
        content: content.trim(),
        type: type.name.toUpperCase(),
        keepImages: keepImages,
        newImages: newImages,
        keepVideo: keepVideo,
        newVideo: newVideo,
      ))
          .toEntity();
}

final communityRepositoryProvider = Provider<CommunityRepository>((ref) {
  return CommunityRepositoryImpl(CommunityRemoteDataSource(ref.watch(dioProvider)));
});
