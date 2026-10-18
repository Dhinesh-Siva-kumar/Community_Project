import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:intl/intl.dart';

part 'home_entities.freezed.dart';

/// "Your Activity" counters (`GET /users/dashboard`, non-admin shape).
@freezed
abstract class UserActivityStats with _$UserActivityStats {
  const factory UserActivityStats({
    @Default(0) int joinedCommunities,
    @Default(0) int userPosts,
    @Default(0) int userBusinesses,
    @Default(0) int userEvents,
    @Default(0) int userJobs,
  }) = _UserActivityStats;
}

@freezed
abstract class JobSummary with _$JobSummary {
  const factory JobSummary({
    required String id,
    required String title,
    String? companyName,
    String? companyLogo,
    String? workMode,
    int? salaryMin,
    int? salaryMax,
    String? salaryCurrency,
    @Default(false) bool salaryHidden,
    String? city,
    String? country,
    DateTime? createdAt,
  }) = _JobSummary;

  const JobSummary._();

  /// "50,000 – 80,000 INR", or null when hidden / not given.
  String? get salaryText {
    if (salaryHidden || (salaryMin == null && salaryMax == null)) return null;
    final f = NumberFormat.decimalPattern();
    final range = [salaryMin, salaryMax].whereType<int>().map(f.format).join(' – ');
    return [range, ?salaryCurrency].join(' ');
  }

  String? get locationText {
    final parts = [city, country].whereType<String>().where((s) => s.isNotEmpty);
    return parts.isEmpty ? null : parts.join(', ');
  }
}

@freezed
abstract class CommunitySuggestion with _$CommunitySuggestion {
  const factory CommunitySuggestion({
    required String id,
    required String name,
    String? image,
    String? categoryName,
    @Default(0) int memberCount,
  }) = _CommunitySuggestion;
}

@freezed
abstract class EventSummary with _$EventSummary {
  const factory EventSummary({
    required String id,
    required String title,
    DateTime? eventDate,
    String? eventTime,
    String? category,
    String? mode,
    String? location,
    String? address,
    String? image,
  }) = _EventSummary;

  const EventSummary._();

  bool get isOnline => mode == 'Online';

  String get placeText => isOnline
      ? 'Online'
      : [location, address].whereType<String>().firstWhere(
            (s) => s.trim().isNotEmpty,
            orElse: () => 'Location to be announced',
          );
}

@freezed
abstract class BusinessSummary with _$BusinessSummary {
  const factory BusinessSummary({
    required String id,
    required String name,
    String? logo,
    String? categoryName,
    String? city,
  }) = _BusinessSummary;

  const BusinessSummary._();

  String get subtitle =>
      [categoryName, city].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
}
