import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/utils/date_utils.dart';

/// A student / mentor profile as shown to other users.
class StudentProfile {
  const StudentProfile({
    required this.userId,
    required this.firstName,
    this.photoUrl,
    this.universityName,
    this.course,
    this.studyLevel,
    this.yearOfStudy,
    this.cityName,
    this.countryName,
    this.graduateStatus,
    this.shortIntro,
    this.languages = const [],
    this.verified = false,
    this.isMentor = false,
    this.mentorBio,
    this.guidanceAreas = const [],
    this.availability,
    this.mentoringType,
    this.matchLevel,
    this.isConnected = false,
    this.isSaved = false,
    this.email,
    this.phone,
    this.lastRejectionReason,
    this.mentorStatus,
    this.raw = const {},
  });

  final String userId;
  final String firstName;
  final String? photoUrl, universityName, course, studyLevel, yearOfStudy, cityName, countryName;

  /// `prospective`, `current_student` or `graduate`.
  final String? graduateStatus;
  final String? shortIntro;
  final List<String> languages;
  final bool verified;

  /// A verified mentor (only verified mentors expose mentor fields).
  final bool isMentor;
  final String? mentorBio;
  final List<String> guidanceAreas;
  final String? availability, mentoringType;

  /// How closely they match the viewer's target: course > university > city > country.
  final String? matchLevel;
  final bool isConnected, isSaved;

  /// Shared only after connecting (contact-sharing model).
  final String? email, phone;

  /// Own profile only.
  final String? lastRejectionReason, mentorStatus;

  /// The API object as received (used to prefill the edit forms).
  final Map<String, dynamic> raw;

  String get studyText => [?course, ?universityName].join(' · ');

  String get placeText => [?cityName, ?countryName].join(', ');

  String get statusText => switch (graduateStatus) {
        'graduate' => 'Graduate',
        'prospective' => 'Prospective student',
        _ => 'Current student',
      };

  StudentProfile withSaved(bool saved) => StudentProfile(
        userId: userId,
        firstName: firstName,
        photoUrl: photoUrl,
        universityName: universityName,
        course: course,
        studyLevel: studyLevel,
        yearOfStudy: yearOfStudy,
        cityName: cityName,
        countryName: countryName,
        graduateStatus: graduateStatus,
        shortIntro: shortIntro,
        languages: languages,
        verified: verified,
        isMentor: isMentor,
        mentorBio: mentorBio,
        guidanceAreas: guidanceAreas,
        availability: availability,
        mentoringType: mentoringType,
        matchLevel: matchLevel,
        isConnected: isConnected,
        isSaved: saved,
        email: email,
        phone: phone,
        lastRejectionReason: lastRejectionReason,
        mentorStatus: mentorStatus,
        raw: raw,
      );

  /// `choosing_university` → `Choosing university`.
  static String areaLabel(String key) {
    final s = key.replaceAll('_', ' ');
    return s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
  }
}

/// A connection request, with the other person's summary.
class StudentRequest {
  const StudentRequest({
    required this.id,
    required this.otherUserId,
    required this.firstName,
    required this.message,
    required this.status,
    this.course,
    this.photoUrl,
    this.verified = false,
    this.createdAt,
  });

  final String id, otherUserId, firstName, message;

  /// `pending`, `accepted` or `declined`.
  final String status;
  final String? course, photoUrl;
  final bool verified;
  final DateTime? createdAt;
}

/// Someone the user is connected with.
class StudentConnection {
  const StudentConnection({
    required this.otherUserId,
    required this.firstName,
    this.course,
    this.photoUrl,
    this.verified = false,
    this.connectedAt,
  });

  final String otherUserId, firstName;
  final String? course, photoUrl;
  final bool verified;
  final DateTime? connectedAt;
}

typedef StudentRequests = ({List<StudentRequest> received, List<StudentRequest> sent});

/// `GET /student-connect/config`.
class StudentConnectConfig {
  const StudentConnectConfig({this.chatEnabled = false, this.paidMentoring = false, this.guidanceGroups = const {}});

  final bool chatEnabled, paidMentoring;

  /// Group key → guidance area keys.
  final Map<String, List<String>> guidanceGroups;
}

class ChatThread {
  const ChatThread({
    required this.id,
    required this.otherUserId,
    required this.firstName,
    this.course,
    this.lastMessage,
    this.lastMessageAt,
    this.unread = 0,
  });

  final String id, otherUserId, firstName;
  final String? course, lastMessage;
  final DateTime? lastMessageAt;
  final int unread;
}

class ChatMessage {
  const ChatMessage({required this.id, required this.senderId, required this.text, this.createdAt, this.readAt});

  final String id, senderId, text;
  final DateTime? createdAt, readAt;
}

/// Student Connect (`/api/student-connect`). Every method throws `ApiException`.
abstract interface class StudentConnectRepository {
  /// The user's own profile, or null when they haven't registered yet.
  Future<StudentProfile?> me();

  /// [filters]: `countryId`, `studyLevel`, `graduateStatus`, `language`, `guidanceArea`, `availability`.
  Future<Paged<StudentProfile>> search({
    int page = 1,
    String? q,
    bool mentorOnly = false,
    bool verifiedOnly = false,
    Map<String, String> filters = const {},
  });

  Future<StudentProfile> profile(String userId);

  /// Returns the new saved state.
  Future<bool> toggleSaved(String userId);

  Future<List<StudentProfile>> saved();

  Future<void> requestConnection(String toUserId, String message);

  Future<StudentRequests> requests();

  Future<void> respond(String requestId, {required bool accept});

  Future<List<StudentConnection>> connections();

  Future<StudentConnectConfig> config();

  /// Creates the user's student profile ([body] = RegisterStudentProfileDto).
  Future<StudentProfile> register(Map<String, Object?> body);

  /// Updates it (resubmits for review when an admin asked for info).
  Future<StudentProfile> updateMe(Map<String, Object?> body);

  /// Uploads a student ID / enrolment letter image; returns the `document`
  /// value to send as `verificationDocument`.
  Future<String> uploadDocument(String filename, List<int> bytes, String mime);

  Future<StudentProfile> applyMentor(Map<String, Object?> body);

  Future<StudentProfile> updateMentor(Map<String, Object?> body);

  Future<List<ChatThread>> threads();

  /// Oldest first; [before] (ISO time) pages back.
  Future<List<ChatMessage>> messages(String threadId, {String? before});

  Future<ChatMessage> send(String threadId, String text);

  Future<void> markRead(String threadId);

  /// [reason]: spam, harassment, misleading, fake_profile or other.
  Future<void> reportUser(String userId, String reason, {String? messageId});

  /// Hides the user from each other in Student Connect.
  Future<void> blockUser(String userId);
}

class StudentConnectRepositoryImpl implements StudentConnectRepository {
  StudentConnectRepositoryImpl(this._dio);

  final Dio _dio;

  static const _base = '/student-connect';

  @override
  Future<StudentProfile?> me() async {
    try {
      return await guardApi(() async {
        final res = await _dio.get<Object?>('$_base/me');
        return parseStudent(jsonObject(res.data));
      });
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<Paged<StudentProfile>> search({
    int page = 1,
    String? q,
    bool mentorOnly = false,
    bool verifiedOnly = false,
    Map<String, String> filters = const {},
  }) =>
      guardApi(() async {
        final res = await _dio.get<Object?>('$_base/search', queryParameters: {
          'page': page,
          'limit': 20,
          if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
          if (mentorOnly) 'mentorOnly': 'true',
          if (verifiedOnly) 'verifiedOnly': 'true',
          ...filters,
        });
        return parsePaged(res.data, parseStudent);
      });

  @override
  Future<StudentProfile> profile(String userId) => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/profile/${Uri.encodeComponent(userId)}');
        return parseStudent(jsonObject(res.data));
      });

  @override
  Future<bool> toggleSaved(String userId) => guardApi(() async {
        final res = await _dio.post<Object?>('$_base/saved/${Uri.encodeComponent(userId)}');
        return jsonObject(res.data)['saved'] == true;
      });

  @override
  Future<List<StudentProfile>> saved() => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/saved');
        return parseList(res.data, (j) => parseStudent(j).withSaved(true));
      });

  @override
  Future<void> requestConnection(String toUserId, String message) => guardApi(() async {
        await _dio.post<Object?>(
          '$_base/connections/requests',
          data: {'toUserId': toUserId, 'message': message.trim()},
        );
      });

  @override
  Future<StudentRequests> requests() => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/connections/requests');
        final body = jsonObject(res.data);
        return (
          received: parseList(body['received'], (j) => _request(j, incoming: true)),
          sent: parseList(body['sent'], (j) => _request(j, incoming: false)),
        );
      });

  @override
  Future<void> respond(String requestId, {required bool accept}) => guardApi(() async {
        await _dio.post<Object?>(
          '$_base/connections/requests/${Uri.encodeComponent(requestId)}/${accept ? 'accept' : 'decline'}',
        );
      });

  @override
  Future<StudentConnectConfig> config() => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/config');
        final j = jsonObject(res.data);
        final groups = j['guidanceAreaGroups'];
        return StudentConnectConfig(
          chatEnabled: j['chatEnabled'] == true,
          paidMentoring: j['paidMentoringSelectable'] == true,
          guidanceGroups: {
            if (groups is Map<String, dynamic>)
              for (final e in groups.entries) e.key: _strings(e.value),
          },
        );
      });

  Future<StudentProfile> _profileCall(Future<Response<Object?>> call) async =>
      parseStudent(jsonObject((await call).data));

  @override
  Future<StudentProfile> register(Map<String, Object?> body) =>
      guardApi(() => _profileCall(_dio.post<Object?>('$_base/register', data: body)));

  @override
  Future<StudentProfile> updateMe(Map<String, Object?> body) =>
      guardApi(() => _profileCall(_dio.patch<Object?>('$_base/me', data: body)));

  @override
  Future<String> uploadDocument(String filename, List<int> bytes, String mime) => guardApi(() async {
        final parts = mime.split('/');
        final form = FormData()
          ..files.add(MapEntry(
            'file',
            MultipartFile.fromBytes(bytes, filename: filename, contentType: DioMediaType(parts.first, parts.last)),
          ));
        final res = await _dio.post<Object?>('$_base/verification-document', data: form);
        return jsonObject(res.data)['document'] as String;
      });

  @override
  Future<StudentProfile> applyMentor(Map<String, Object?> body) =>
      guardApi(() => _profileCall(_dio.post<Object?>('$_base/mentor/apply', data: body)));

  @override
  Future<StudentProfile> updateMentor(Map<String, Object?> body) =>
      guardApi(() => _profileCall(_dio.patch<Object?>('$_base/mentor/me', data: body)));

  @override
  Future<List<ChatThread>> threads() => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/chat/threads');
        return parseList(
          res.data,
          (j) => ChatThread(
            id: '${j['id']}',
            otherUserId: '${j['otherUserId']}',
            firstName: _s(j['firstName']) ?? 'Student',
            course: _s(j['course']),
            lastMessage: _s(j['lastMessagePreview']),
            lastMessageAt: parseServerDate(_s(j['lastMessageAt'])),
            unread: (j['unreadCount'] as num?)?.toInt() ?? 0,
          ),
        );
      });

  static ChatMessage _message(Map<String, dynamic> j) => ChatMessage(
        id: '${j['id']}',
        senderId: '${j['senderUserId']}',
        text: _s(j['text']) ?? '',
        createdAt: parseServerDate(_s(j['createdAt'])),
        readAt: parseServerDate(_s(j['readAt'])),
      );

  @override
  Future<List<ChatMessage>> messages(String threadId, {String? before}) => guardApi(() async {
        final res = await _dio.get<Object?>(
          '$_base/chat/threads/${Uri.encodeComponent(threadId)}/messages',
          queryParameters: {'limit': 30, 'before': ?before},
        );
        return parseList(res.data, _message);
      });

  @override
  Future<ChatMessage> send(String threadId, String text) => guardApi(() async {
        final res = await _dio.post<Object?>(
          '$_base/chat/threads/${Uri.encodeComponent(threadId)}/messages',
          data: {'text': text.trim()},
        );
        return _message(jsonObject(res.data));
      });

  @override
  Future<void> markRead(String threadId) => guardApi(() async {
        await _dio.post<Object?>('$_base/chat/threads/${Uri.encodeComponent(threadId)}/read');
      });

  @override
  Future<void> reportUser(String userId, String reason, {String? messageId}) => guardApi(() async {
        await _dio.post<Object?>('$_base/reports', data: {
          'targetUserId': userId,
          'reason': reason,
          'messageId': ?messageId,
        });
      });

  @override
  Future<void> blockUser(String userId) => guardApi(() async {
        await _dio.post<Object?>('$_base/block/${Uri.encodeComponent(userId)}');
      });

  @override
  Future<List<StudentConnection>> connections() => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/connections');
        return parseList(
          res.data,
          (j) => StudentConnection(
            otherUserId: '${j['otherUserId']}',
            firstName: _s(j['firstName']) ?? 'Student',
            course: _s(j['course']),
            photoUrl: _s(j['photoUrl']),
            verified: j['verified'] == true,
            connectedAt: parseServerDate(_s(j['connectedAt'])),
          ),
        );
      });

  static StudentRequest _request(Map<String, dynamic> j, {required bool incoming}) => StudentRequest(
        id: '${j['id']}',
        otherUserId: '${incoming ? j['fromUserId'] : j['toUserId']}',
        firstName: _s(j['firstName']) ?? 'Student',
        message: _s(j['message']) ?? '',
        status: _s(j['status']) ?? 'pending',
        course: _s(j['course']),
        photoUrl: _s(j['photoUrl']),
        verified: j['verified'] == true,
        createdAt: parseServerDate(_s(j['createdAt'])),
      );
}

String? _s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

List<String> _strings(Object? v) =>
    v is List<dynamic> ? [for (final e in v) if (e is String && e.isNotEmpty) e] : const [];

StudentProfile parseStudent(Map<String, dynamic> j) {
  final mentorStatus = _s(j['mentorStatus']);
  final year = j['yearOfStudy'];
  return StudentProfile(
    userId: '${j['userId']}',
    firstName: _s(j['firstName']) ?? 'Student',
    photoUrl: _s(j['photoUrl']),
    universityName: _s(j['universityName']) ?? _s(j['universityFreeText']),
    course: _s(j['course']),
    studyLevel: _s(j['studyLevel']),
    yearOfStudy: year == null ? null : '$year',
    cityName: _s(j['cityName']) ?? _s(j['cityFreeText']),
    countryName: _s(j['countryName']),
    graduateStatus: _s(j['graduateStatus']),
    shortIntro: _s(j['shortIntro']),
    languages: _strings(j['languages']),
    verified: j['verificationStatus'] == 'verified',
    isMentor: mentorStatus == 'verified',
    mentorBio: _s(j['mentorBio']),
    guidanceAreas: _strings(j['guidanceAreas']),
    availability: _s(j['availabilityStatus']),
    mentoringType: _s(j['mentoringType']),
    matchLevel: _s(j['matchLevel']),
    isConnected: j['isConnected'] == true,
    isSaved: j['isSaved'] == true,
    email: _s(j['email']),
    phone: _s(j['phone']),
    lastRejectionReason: _s(j['lastRejectionReason']),
    mentorStatus: mentorStatus,
    raw: j,
  );
}

final studentConnectRepositoryProvider = Provider<StudentConnectRepository>((ref) {
  return StudentConnectRepositoryImpl(ref.watch(dioProvider));
});
