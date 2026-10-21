import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/entities/auth_entities.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../network/dio_client.dart';
import '../network/json_utils.dart';

/// A pickable reference item (state, city, category, university, …).
class RefItem {
  const RefItem(this.id, this.name);

  /// Numeric ids as strings, uuids as-is.
  final String id;
  final String name;

  int? get intId => int.tryParse(id);

  @override
  bool operator ==(Object other) => other is RefItem && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Public lookup lists used by the create / edit forms
/// (`/api/master-data`, category endpoints, `/api/upload`).
class ReferenceRepository {
  ReferenceRepository(this._dio);

  final Dio _dio;

  /// `{ success, count, data: [...] }` lists.
  Future<List<RefItem>> _master(String path, Map<String, Object?> query, String idKey, String nameKey) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(path, queryParameters: {
          for (final e in query.entries)
            if (e.value != null) e.key: e.value,
        });
        return parseDataList(res.data, (j) => RefItem('${j[idKey]}', '${j[nameKey]}'));
      });

  /// States / regions of a country (all division levels, flat).
  Future<List<RefItem>> states(int countryId) =>
      _master('/master-data/states', {'countryId': countryId}, 'id', 'name');

  Future<List<RefItem>> cities(int stateId) => _master('/master-data/cities', {'stateId': stateId}, 'id', 'name');

  /// Community categories.
  Future<List<RefItem>> interests() => _master('/master-data/interests', const {}, 'interest_id', 'interest_name');

  Future<List<RefItem>> universities(int countryId) =>
      _master('/master-data/universities', {'countryId': countryId}, 'id', 'name');

  Future<List<RefItem>> courses({int? universityId, String? studyLevel}) =>
      _master('/master-data/courses', {'universityId': universityId, 'studyLevel': studyLevel}, 'id', 'name');

  /// Uploads one image to `/api/upload` and returns its `/uploads/...` path.
  /// [folder] is `communities` or `student-connect`.
  Future<String> uploadImage({required String folder, required String filename, required List<int> bytes, String subtype = 'jpeg'}) =>
      guardApi(() async {
        final form = FormData()
          ..fields.add(MapEntry('folder', folder))
          ..files.add(MapEntry(
            'file',
            MultipartFile.fromBytes(bytes, filename: filename, contentType: DioMediaType('image', subtype)),
          ));
        final res = await _dio.post<Object?>('/upload', data: form);
        return jsonObject(res.data)['path'] as String;
      });
}

final referenceRepositoryProvider = Provider<ReferenceRepository>((ref) {
  return ReferenceRepository(ref.watch(dioProvider));
});

final statesProvider = FutureProvider.autoDispose.family<List<RefItem>, int>(
  (ref, countryId) => ref.watch(referenceRepositoryProvider).states(countryId),
);

final citiesProvider = FutureProvider.autoDispose.family<List<RefItem>, int>(
  (ref, stateId) => ref.watch(referenceRepositoryProvider).cities(stateId),
);

final interestsProvider = FutureProvider.autoDispose<List<RefItem>>(
  (ref) => ref.watch(referenceRepositoryProvider).interests(),
);

/// Countries (reuses the cached list from registration).
final countryListProvider = Provider.autoDispose<AsyncValue<List<Country>>>(
  (ref) => ref.watch(countriesProvider),
);
