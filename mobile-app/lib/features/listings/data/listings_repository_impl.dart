import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/utils/date_utils.dart';
import '../../community/domain/entities/community.dart';
import '../domain/listing.dart';
import '../domain/listings_repository.dart';

class ListingsRepositoryImpl implements ListingsRepository {
  ListingsRepositoryImpl(this._dio);

  final Dio _dio;

  static const pageSize = 10;

  @override
  Future<Paged<Listing>> list(ListingKind kind, ListingQuery query, {int page = 1}) =>
      guardApi(() async {
        final path = switch (query.scope) {
          ListingScope.all => '/${kind.api}',
          ListingScope.saved => '/${kind.api}/saved',
          ListingScope.mine => '/${kind.api}/mine',
        };
        final res = await _dio.get<Object?>(
          path,
          queryParameters: {
            'page': page,
            'limit': pageSize,
            if (query.search.trim().isNotEmpty) 'search': query.search.trim(),
            ...query.filters,
          },
        );
        return parsePaged(res.data, (j) => parseListing(kind, j));
      });

  @override
  Future<Job> job(String id) => _one('/jobs/${Uri.encodeComponent(id)}', parseJob);

  @override
  Future<Business> business(String id) =>
      _one('/business/${Uri.encodeComponent(id)}', parseBusiness);

  @override
  Future<Event> event(String id) => _one('/events/${Uri.encodeComponent(id)}', parseEvent);

  @override
  Future<List<Event>> relatedEvents(String id) => guardApi(() async {
        final res = await _dio.get<Object?>('/events/${Uri.encodeComponent(id)}/related', queryParameters: {'limit': 6});
        final data = res.data is List<dynamic> ? res.data as List<dynamic> : jsonObject(res.data)['data'] as List<dynamic>? ?? const [];
        return [for (final e in data) if (e is Map<String, dynamic>) parseEvent(e)];
      });

  Future<T> _one<T>(String path, T Function(Map<String, dynamic>) parse) => guardApi(() async {
        final res = await _dio.get<Object?>(path);
        return parse(jsonObject(res.data));
      });

  @override
  Future<void> setSaved(ListingKind kind, String id, bool saved) =>
      _toggle('/${kind.api}/${Uri.encodeComponent(id)}/save', saved);

  @override
  Future<void> setJobInterest(String id, bool interested) =>
      _toggle('/jobs/${Uri.encodeComponent(id)}/interest', interested);

  /// POST to turn on, DELETE to turn off. "Already on" (409) / "already off"
  /// (404) mean the server already agrees, so they count as success.
  Future<void> _toggle(String path, bool on) async {
    try {
      await guardApi(() => on ? _dio.post<Object?>(path) : _dio.delete<Object?>(path));
    } on ApiException catch (e) {
      if (e.statusCode != (on ? 409 : 404)) rethrow;
    }
  }

  @override
  Future<Listing> save(
    ListingKind kind,
    Map<String, Object?> fields, {
    String? id,
    Map<String, List<PickedImage>> files = const {},
  }) =>
      guardApi(() async {
        final clean = {
          for (final e in fields.entries)
            if (e.value != null) e.key: e.value,
        };
        final hasFiles = files.values.any((l) => l.isNotEmpty);
        final Object data;
        if (!hasFiles) {
          data = clean;
        } else {
          final form = FormData();
          for (final MapEntry(:key, :value) in clean.entries) {
            if (value is List) {
              form.fields.addAll([for (final v in value) MapEntry(key, '$v')]);
            } else if (value is Map) {
              form.fields.add(MapEntry(key, jsonEncode(value)));
            } else {
              form.fields.add(MapEntry(key, '$value'));
            }
          }
          for (final MapEntry(:key, :value) in files.entries) {
            for (final img in value) {
              form.files.add(MapEntry(
                key,
                MultipartFile.fromBytes(img.bytes, filename: img.name, contentType: DioMediaType('image', img.subtype)),
              ));
            }
          }
          data = form;
        }
        final path = id == null ? '/${kind.api}' : '/${kind.api}/${Uri.encodeComponent(id)}';
        final res = id == null ? await _dio.post<Object?>(path, data: data) : await _dio.put<Object?>(path, data: data);
        return parseListing(kind, jsonObject(res.data));
      });

  @override
  Future<void> delete(ListingKind kind, String id) => guardApi(() async {
        await _dio.delete<Object?>('/${kind.api}/${Uri.encodeComponent(id)}');
      });

  @override
  Future<List<ListingCategory>> categories(ListingKind kind, {bool activeOnly = true}) => guardApi(() async {
        final res = await _dio.get<Object?>(
          '/${kind.api}/categories',
          queryParameters: {if (activeOnly) 'activeOnly': 'true'},
        );
        return parseList(res.data, (j) {
          final count = j['_count'];
          final n = count is Map<String, dynamic> ? (count['businesses'] ?? count['events']) : null;
          return ListingCategory(
            id: '${j['id']}',
            name: j['name'] as String? ?? '',
            count: n is num ? n.toInt() : 0,
            description: _s(j['description']),
            isActive: (j['isActive'] ?? j['is_active']) != false,
            displayOrder: _i(j['displayOrder'] ?? j['display_order']) ?? 0,
            isCritical: (j['isCritical'] ?? j['is_critical']) == true,
          );
        });
      });

  @override
  Future<void> saveCategory(ListingKind kind, Map<String, Object?> body, {String? id}) => guardApi(() async {
        final path = '/${kind.api}/categories${id == null ? '' : '/${Uri.encodeComponent(id)}'}';
        id == null ? await _dio.post<Object?>(path, data: body) : await _dio.put<Object?>(path, data: body);
      });

  @override
  Future<void> deleteCategory(ListingKind kind, String id) => guardApi(() async {
        await _dio.delete<Object?>('/${kind.api}/categories/${Uri.encodeComponent(id)}');
      });
}

final listingsRepositoryProvider = Provider<ListingsRepository>((ref) {
  return ListingsRepositoryImpl(ref.watch(dioProvider));
});

// ── Parsing (lenient: optional fields may be missing or null) ───────────────

String? _s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

int? _i(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);

double? _d(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);

bool _b(Object? v) => v == true;

/// Fields shared by every listing kind (owner, location ids, visibility).
({String? ownerId, int? countryId, int? stateId, int? cityId, String? visibilityType}) _common(Map<String, dynamic> j) {
  final user = j['user'];
  return (
    ownerId: _s(j['userId']) ?? _s(j['user_id']) ?? (user is Map<String, dynamic> ? _s('${user['id']}') : null),
    countryId: _i(j['countryId'] ?? j['country_id']),
    stateId: _i(j['stateId'] ?? j['state_id']),
    cityId: _i(j['cityId'] ?? j['city_id']),
    visibilityType: _s(j['visibilityType']) ?? _s(j['visibility_type']),
  );
}

/// `18:00:00` → `18:00`.
String? _hhmm(Object? v) {
  final t = _s(v);
  return t == null || t.length <= 5 ? t : t.substring(0, 5);
}

List<String> _strings(Object? v) =>
    v is List<dynamic> ? [for (final e in v) if (e is String && e.trim().isNotEmpty) e] : const [];

String? _poster(Object? user) {
  if (user is! Map<String, dynamic>) return null;
  return _s(user['displayName']) ?? _s(user['userName']);
}

Listing parseListing(ListingKind kind, Map<String, dynamic> j) => switch (kind) {
      ListingKind.jobs => parseJob(j),
      ListingKind.business => parseBusiness(j),
      ListingKind.events => parseEvent(j),
    };

Job parseJob(Map<String, dynamic> j) {
  final c = _common(j);
  return Job(
      id: j['id'] as String,
      ownerId: c.ownerId,
      countryId: c.countryId,
      stateId: c.stateId,
      cityId: c.cityId,
      visibilityType: c.visibilityType,
      title: _s(j['title']) ?? 'Untitled job',
      isSaved: _b(j['isSaved']),
      isInterested: _b(j['isInterested']),
      status: _s(j['status']) ?? 'APPROVED',
      rejectionReason: _s(j['rejectionReason']),
      companyName: _s(j['companyName']),
      companyLogo: _s(j['companyLogo']),
      companyWebsite: _s(j['companyWebsite']),
      jobType: _s(j['jobType']),
      workMode: _s(j['workMode']),
      shiftType: _s(j['shiftType']),
      education: _s(j['education']),
      city: _s(j['city']),
      state: _s(j['state']),
      country: _s(j['country']),
      fullAddress: _s(j['fullAddress']),
      salaryMin: _i(j['salaryMin']),
      salaryMax: _i(j['salaryMax']),
      salaryCurrency: _s(j['salaryCurrency']),
      salaryType: _s(j['salaryType']),
      salaryHidden: _b(j['salaryHidden']),
      expMin: _i(j['expMin']),
      expMax: _i(j['expMax']),
      openings: _i(j['openings']),
      description: _s(j['description']) ?? _s(j['specification']),
      responsibilities: _s(j['responsibilities']),
      qualifications: _s(j['qualifications']),
      requirements: _s(j['requirements']),
      benefits: _s(j['benefits']),
      skills: _strings(j['skills']),
      workingDays: _strings(j['workingDays']),
      workStartTime: _s(j['workStartTime']),
      workEndTime: _s(j['workEndTime']),
      contactPerson: _s(j['contactPerson']),
      contactEmail: _s(j['contactEmail']),
      contactPhone: _s(j['contactPhone']),
      applicationUrl: _s(j['applicationUrl']),
      applicationDeadline: parseServerDate(_s(j['applicationDeadline'])),
      isExpired: _b(j['isExpired']),
      isClosingSoon: _b(j['isClosingSoon']),
      visaSponsorship: _s(j['visaSponsorship']),
      postedBy: _poster(j['user']),
      createdAt: parseServerDate(_s(j['createdAt'])),
    );
}

Map<String, DayHours> _hours(Object? json) {
  if (json is! Map<String, dynamic>) return const {};
  final days = json['days'];
  if (days is! Map<String, dynamic>) return const {};
  return {
    for (final MapEntry(:key, :value) in days.entries)
      if (value is Map<String, dynamic>)
        key: DayHours(open: _s(value['open']), close: _s(value['close']), is24h: _b(value['is24h'])),
  };
}

Business parseBusiness(Map<String, dynamic> j) {
  final category = j['category'];
  final c = _common(j);
  return Business(
    id: j['id'] as String,
    ownerId: c.ownerId,
    countryId: c.countryId,
    stateId: c.stateId,
    cityId: c.cityId,
    visibilityType: c.visibilityType,
    categoryId: _s(j['categoryId']) ?? _s(j['category_id']) ?? (category is Map<String, dynamic> ? _s('${category['id']}') : null),
    name: _s(j['name']) ?? 'Business',
    isSaved: _b(j['isSaved']),
    status: _s(j['status']) ?? 'APPROVED',
    rejectionReason: _s(j['rejectionReason']),
    description: _s(j['description']),
    logo: _s(j['logo']),
    categoryName: category is Map<String, dynamic> ? _s(category['name']) : null,
    address: _s(j['address']),
    city: _s(j['cityName']) ?? _s(j['city']),
    state: _s(j['stateName']) ?? _s(j['state']),
    country: _s(j['countryName']) ?? _s(j['country']),
    pincode: _s(j['pincode']),
    phone: _s(j['phone']),
    email: _s(j['email']),
    website: _s(j['website']),
    whatsapp: _s(j['whatsapp']),
    mapsLink: _s(j['mapsLink']),
    latitude: _d(j['latitude']),
    longitude: _d(j['longitude']),
    images: _strings(j['images']),
    menuImages: _strings(j['menuImages']),
    hours: _hours(j['openingHoursJson']),
    openingHoursText: _s(j['openingHours']),
    openingDaysText: _s(j['openingDays']),
    postedBy: _poster(j['user']),
    createdAt: parseServerDate(_s(j['createdAt'])),
  );
}

Event parseEvent(Map<String, dynamic> j) {
  final c = _common(j);
  return Event(
      id: j['id'] as String,
      ownerId: c.ownerId,
      countryId: c.countryId,
      stateId: c.stateId,
      cityId: c.cityId,
      visibilityType: c.visibilityType,
      title: _s(j['title']) ?? 'Event',
      isSaved: _b(j['isSaved']),
      status: _s(j['status']) ?? 'APPROVED',
      rejectionReason: _s(j['rejectionReason']),
      description: _s(j['description']),
      images: _strings(j['images']),
      eventDate: parseServerDate(_s(j['eventDate'])),
      eventTime: _hhmm(j['eventTime']),
      eventEndTime: _hhmm(j['eventEndTime']),
      timezone: _s(j['timezone']),
      category: _s(j['eventCategory']),
      mode: _s(j['eventMode']),
      locationLink: _s(j['locationLink']),
      bookingUrl: _s(j['bookingUrl']),
      address: _s(j['address']),
      venue: _s(j['location']),
      pincode: _s(j['pincode']),
      country: _s(j['country']),
      postedBy: _poster(j['user']),
    );
}
