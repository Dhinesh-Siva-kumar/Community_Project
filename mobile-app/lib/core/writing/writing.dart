import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/dio_client.dart';
import '../network/json_utils.dart';

/// Grammar/spelling correction only — same language and meaning.
class GrammarResult {
  const GrammarResult({required this.corrected, required this.changed});

  factory GrammarResult.fromJson(Map<String, dynamic> j) =>
      GrammarResult(corrected: (j['corrected'] as String?) ?? '', changed: j['changed'] == true);

  final String corrected;
  final bool changed;
}

/// `POST /api/writing/grammar` (the web's WritingService). Throws
/// `ApiException` (503 when the server has no OPENAI_API_KEY, 502 on an AI failure).
class WritingRepository {
  WritingRepository(this._dio);

  final Dio _dio;

  Future<GrammarResult> fixGrammar(String text) => guardApi(() async {
        final res = await _dio.post<Object?>('/writing/grammar', data: {'text': text});
        return GrammarResult.fromJson(jsonObject(res.data));
      });
}

final writingRepositoryProvider = Provider<WritingRepository>((ref) => WritingRepository(ref.watch(dioProvider)));
