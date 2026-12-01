import 'package:tamilya/core/utils/roles.dart';

import '../../../core/network/json_utils.dart';
import '../../community/domain/entities/community.dart';
import '../../feed/domain/entities/post.dart';

/// The signed-in user's full profile (`GET /users/profile`).
class UserProfile {
  const UserProfile({
    required this.id,
    required this.userName,
    required this.displayName,
    required this.role,
    this.email,
    this.phoneNo,
    this.whatsappNo,
    this.avatar,
    this.countryId,
    this.country,
    this.state,
    this.location,
    this.pincode,
    this.bio,
    this.occupation,
    this.company,
    this.website,
    this.linkedinUrl,
    this.isTrusted = false,
    this.chatAllowed = true,
    this.showPresence = true,
    this.profileCompletion = 0,
    this.communityCount = 0,
    this.createdAt,
  });

  final String id, userName, displayName, role;
  final String? email, phoneNo, whatsappNo, avatar;
  final int? countryId;
  final String? country, state, location, pincode;
  final String? bio, occupation, company, website, linkedinUrl;
  final bool isTrusted;

  /// false = hidden from member search and nobody can message the user.
  final bool chatAllowed;

  /// false = hides this user's online/last-seen from others, and — reciprocally — hides everyone else's from them.
  final bool showPresence;

  /// 0–100, computed by the server.
  final int profileCompletion;
  final int communityCount;
  final DateTime? createdAt;

  bool get isAdmin => isAdminRole(role);

  UserProfile copyWithChatAllowed(bool value) => UserProfile(
        id: id, userName: userName, displayName: displayName, role: role,
        email: email, phoneNo: phoneNo, whatsappNo: whatsappNo, avatar: avatar,
        countryId: countryId, country: country, state: state, location: location, pincode: pincode,
        bio: bio, occupation: occupation, company: company, website: website, linkedinUrl: linkedinUrl,
        isTrusted: isTrusted, chatAllowed: value, showPresence: showPresence, profileCompletion: profileCompletion,
        communityCount: communityCount, createdAt: createdAt,
      );

  UserProfile copyWithShowPresence(bool value) => UserProfile(
        id: id, userName: userName, displayName: displayName, role: role,
        email: email, phoneNo: phoneNo, whatsappNo: whatsappNo, avatar: avatar,
        countryId: countryId, country: country, state: state, location: location, pincode: pincode,
        bio: bio, occupation: occupation, company: company, website: website, linkedinUrl: linkedinUrl,
        isTrusted: isTrusted, chatAllowed: chatAllowed, showPresence: value, profileCompletion: profileCompletion,
        communityCount: communityCount, createdAt: createdAt,
      );
}

/// Editable profile fields. Null = leave unchanged; '' = clear.
class ProfileUpdate {
  const ProfileUpdate({
    this.displayName,
    this.bio,
    this.whatsappNo,
    this.occupation,
    this.company,
    this.website,
    this.linkedinUrl,
    this.location,
  });

  final String? displayName, bio, whatsappNo, occupation, company, website, linkedinUrl, location;

  Map<String, String> toFields() => {
        'displayName': ?displayName,
        'bio': ?bio,
        'whatsappNo': ?whatsappNo,
        'occupation': ?occupation,
        'company': ?company,
        'website': ?website,
        'linkedinUrl': ?linkedinUrl,
        'location': ?location,
      };
}

/// Notification settings (`/notifications/preferences`).
class NotificationPreferences {
  const NotificationPreferences({this.mutedTypes = const {}, this.emailDigestEnabled = false});

  final Set<String> mutedTypes;
  final bool emailDigestEnabled;

  NotificationPreferences copyWith({Set<String>? mutedTypes, bool? emailDigestEnabled}) =>
      NotificationPreferences(
        mutedTypes: mutedTypes ?? this.mutedTypes,
        emailDigestEnabled: emailDigestEnabled ?? this.emailDigestEnabled,
      );
}

/// Every method throws `ApiException`.
abstract interface class ProfileRepository {
  Future<UserProfile> getProfile();

  /// Updates text fields and, when [avatar] is given, the profile photo.
  Future<UserProfile> updateProfile(ProfileUpdate update, {PickedImage? avatar});
  Future<void> setChatAllowed(bool value);
  Future<void> setShowPresence(bool value);

  Future<Paged<Post>> savedPosts({int page = 1});

  Future<NotificationPreferences> getPreferences();
  Future<NotificationPreferences> setPreferences(NotificationPreferences prefs);

  /// `DELETE /users/me` — permanent; the backend refuses admin accounts.
  Future<void> deleteAccount();

  Future<List<BlockedMember>> blockedMembers();
  Future<void> blockMember(String userId);
  Future<void> unblockMember(String userId);
}

/// A member the signed-in user blocked (their posts/comments are hidden).
class BlockedMember {
  const BlockedMember({required this.id, required this.userName, required this.displayName, this.avatar});

  final String id;
  final String userName;
  final String displayName;
  final String? avatar;
}
