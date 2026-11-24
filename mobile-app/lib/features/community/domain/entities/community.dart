import 'dart:typed_data';

import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../feed/domain/entities/post.dart';

part 'community.freezed.dart';

@freezed
abstract class Community with _$Community {
  const factory Community({
    required String id,
    required String name,
    @Default('') String description,
    String? image,
    String? location,
    String? country,
    int? countryId,
    @Default([]) List<int> interestIds,
    String? categoryName,
    @Default(0) int memberCount,
    @Default(0) int postCount,
    @Default(false) bool isJoined,
    @Default(false) bool isPrivate,
    @Default(false) bool isGlobal,
    @Default(false) bool isHub,
    @Default(false) bool isDefault,

    /// The official community: nobody can leave it (the server refuses).
    @Default(false) bool isReadonly,

    /// Admins can see inactive communities (`is_active = false`).
    @Default(true) bool isActive,

    /// Backend `community_modes`: `HELP`, `EMERGENCY`, `ENQUIRE`.
    @Default([]) List<String> modes,
    @Default([]) List<String> rules,
    String? createdById,
    String? createdByName,
    String? createdByUserName,
    DateTime? createdAt,

    /// `PENDING`, `APPROVED`, `REJECTED` or `NEEDS_INFO`.
    @Default('APPROVED') String status,
    String? rejectionReason,
  }) = _Community;

  const Community._();

  /// Same labels as the web detail page.
  String get visibilityLabel => isPrivate
      ? 'Private'
      : isGlobal
          ? 'Global'
          : 'Default';

  /// Post types a member can pick here: General plus the community's modes.
  List<PostType> get postTypes => [
        PostType.general,
        if (modes.contains('HELP')) PostType.help,
        if (modes.contains('EMERGENCY')) PostType.emergency,
        if (modes.contains('ENQUIRE')) PostType.enquiry,
      ];

  /// Web admin wording: approval chip while not approved, else Active / Inactive.
  String get adminStatus => status != 'APPROVED' ? status : (isActive ? 'ACTIVE' : 'INACTIVE');

  /// Sent back to its creator for changes; admins can't act on it until resubmitted.
  bool get needsInfo => status == 'NEEDS_INFO';

  bool isOwnedBy(String? userId) => userId != null && createdById == userId;
}

@freezed
abstract class CommunityMember with _$CommunityMember {
  const factory CommunityMember({
    required String userId,
    required String displayName,
    required String userName,
    String? avatar,
    String? country,
    DateTime? joinedAt,
  }) = _CommunityMember;

  const CommunityMember._();

  String get name => displayName.isNotEmpty ? displayName : userName;
}

/// A video chosen for a post (mp4 / webm, up to 100 MB).
class PickedVideo {
  const PickedVideo({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  static const maxBytes = 100 * 1024 * 1024;

  String get subtype => name.toLowerCase().endsWith('.webm') ? 'webm' : 'mp4';
}

/// An image chosen for a new post (bytes, so it works on web too).
class PickedImage {
  const PickedImage({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  /// MIME subtype the backend accepts (`jpeg`, `png`, `gif`, `webp`).
  String get subtype {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    return switch (ext) {
      'png' => 'png',
      'gif' => 'gif',
      'webp' => 'webp',
      _ => 'jpeg',
    };
  }
}
