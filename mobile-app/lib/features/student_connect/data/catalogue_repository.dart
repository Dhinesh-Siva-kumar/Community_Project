import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';

/// An admin-managed university (`master_universities`).
class CatalogueUniversity {
  const CatalogueUniversity({
    required this.id,
    required this.name,
    this.countryId,
    this.countryName,
    this.regionId,
    this.regionName,
    this.cityId,
    this.cityName,
    this.studentCount = 0,
    this.courseCount = 0,
  });

  final int id;
  final String name;
  final int? countryId, regionId, cityId;
  final String? countryName, regionName, cityName;
  final int studentCount, courseCount;

  String get place => [?cityName, ?regionName, ?countryName].join(', ');
}

/// An admin-managed course (`master_courses`).
typedef CatalogueCourse = ({int id, String name, int studentCount});

/// A course offered by a university at a study level (`master_university_courses`).
typedef UniversityCourseLink = ({int id, int courseId, String courseName, String? studyLevel});

/// Student Connect ▸ Universities & Courses catalogue (admin). Every method
/// throws `ApiException`.
class CatalogueRepository {
  CatalogueRepository(this._dio);

  final Dio _dio;

  static const _base = '/master-data/admin';

  static int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
  static String? _str(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

  Future<Paged<CatalogueUniversity>> universities({int page = 1, String? search, int? countryId}) => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/universities', queryParameters: {
          'page': page,
          'limit': 20,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          'countryId': ?countryId,
        });
        return parsePaged(
          res.data,
          (j) => CatalogueUniversity(
            id: _int(j['id']) ?? 0,
            name: _str(j['name']) ?? '',
            countryId: _int(j['countryId']),
            countryName: _str(j['countryName']),
            regionId: _int(j['regionId']),
            regionName: _str(j['regionName']),
            cityId: _int(j['cityId']),
            cityName: _str(j['cityName']),
            studentCount: _int(j['studentCount']) ?? 0,
            courseCount: _int(j['courseCount']) ?? 0,
          ),
        );
      });

  /// Creates when [id] is null, otherwise updates.
  Future<void> saveUniversity({int? id, required String name, required int countryId, int? regionId, int? cityId}) =>
      guardApi(() async {
        final body = {'name': name.trim(), 'countryId': countryId, 'regionId': regionId, 'cityId': cityId};
        id == null
            ? await _dio.post<Object?>('$_base/universities', data: body)
            : await _dio.patch<Object?>('$_base/universities/$id', data: body);
      });

  Future<void> deleteUniversity(int id) => guardApi(() async {
        await _dio.delete<Object?>('$_base/universities/$id');
      });

  Future<List<UniversityCourseLink>> universityCourses(int universityId) => guardApi(() async {
        final j = jsonObject((await _dio.get<Object?>('$_base/universities/$universityId/courses')).data);
        return [
          if (j['data'] is List<dynamic>)
            for (final r in j['data'] as List<dynamic>)
              if (r is Map<String, dynamic>)
                (
                  id: _int(r['id']) ?? 0,
                  courseId: _int(r['courseId']) ?? 0,
                  courseName: _str(r['courseName']) ?? '',
                  studyLevel: _str(r['studyLevel']),
                ),
        ];
      });

  Future<void> linkCourse(int universityId, int courseId, String? studyLevel) => guardApi(() async {
        await _dio.post<Object?>('$_base/universities/$universityId/courses', data: {
          'courseId': courseId,
          'studyLevel': studyLevel,
        });
      });

  Future<void> unlinkCourse(int linkId) => guardApi(() async {
        await _dio.delete<Object?>('$_base/university-courses/$linkId');
      });

  Future<Paged<CatalogueCourse>> courses({int page = 1, String? search, int limit = 20}) => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/courses', queryParameters: {
          'page': page,
          'limit': limit,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        });
        return parsePaged(
          res.data,
          (j) => (id: _int(j['id']) ?? 0, name: _str(j['name']) ?? '', studentCount: _int(j['studentCount']) ?? 0),
        );
      });

  Future<void> saveCourse({int? id, required String name}) => guardApi(() async {
        final body = {'name': name.trim()};
        id == null
            ? await _dio.post<Object?>('$_base/courses', data: body)
            : await _dio.patch<Object?>('$_base/courses/$id', data: body);
      });

  Future<void> deleteCourse(int id) => guardApi(() async {
        await _dio.delete<Object?>('$_base/courses/$id');
      });
}

final catalogueRepositoryProvider = Provider<CatalogueRepository>((ref) => CatalogueRepository(ref.watch(dioProvider)));
