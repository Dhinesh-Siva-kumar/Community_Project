import '../../../../core/network/api_exception.dart';

/// Splits an [ApiException] into per-field errors (shown under the matching
/// input via `forceErrorText`) and a general message (shown in a banner).
class ServerErrors {
  const ServerErrors({this.fields = const {}, this.general});

  /// Maps backend error codes that describe one field to that field's
  /// backend name (e.g. `USERNAME_ALREADY_TAKEN` → `user_name`).
  factory ServerErrors.from(
    ApiException e, {
    Map<String, String> codeToField = const {},
  }) {
    final fields = Map<String, String>.of(e.fieldErrors);
    final field = codeToField[e.code];
    if (field != null) {
      fields[field] = e.message;
      return ServerErrors(fields: fields);
    }
    return ServerErrors(fields: fields, general: e.message);
  }

  static const none = ServerErrors();

  final Map<String, String> fields;
  final String? general;

  String? operator [](String field) => fields[field];

  /// Clears one field's error once the user edits it.
  ServerErrors without(String field) => fields.containsKey(field)
      ? ServerErrors(fields: Map.of(fields)..remove(field), general: general)
      : this;
}
