// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'admin_dtos.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$AdminStatsDto {

 int get totalUsers; int get totalCommunities; int get totalPosts; int get totalBusinesses; int get totalEvents; int get totalJobs; int get totalStudents; int get pendingPosts; int get pendingCommunityApproval; int get pendingBusinessVerification; int get pendingJobApproval; int get pendingEventApproval; int get pendingStudentVerification; int get activeToday; int get activeWeek; int get activeMonth; List<ActivityItemDto> get recentActivity; List<NewMemberDto> get newestUsers;
/// Create a copy of AdminStatsDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminStatsDtoCopyWith<AdminStatsDto> get copyWith => _$AdminStatsDtoCopyWithImpl<AdminStatsDto>(this as AdminStatsDto, _$identity);

  /// Serializes this AdminStatsDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as AdminStatsDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminStatsDto&&(identical(other.totalUsers, _this.totalUsers) || other.totalUsers == _this.totalUsers)&&(identical(other.totalCommunities, _this.totalCommunities) || other.totalCommunities == _this.totalCommunities)&&(identical(other.totalPosts, _this.totalPosts) || other.totalPosts == _this.totalPosts)&&(identical(other.totalBusinesses, _this.totalBusinesses) || other.totalBusinesses == _this.totalBusinesses)&&(identical(other.totalEvents, _this.totalEvents) || other.totalEvents == _this.totalEvents)&&(identical(other.totalJobs, _this.totalJobs) || other.totalJobs == _this.totalJobs)&&(identical(other.totalStudents, _this.totalStudents) || other.totalStudents == _this.totalStudents)&&(identical(other.pendingPosts, _this.pendingPosts) || other.pendingPosts == _this.pendingPosts)&&(identical(other.pendingCommunityApproval, _this.pendingCommunityApproval) || other.pendingCommunityApproval == _this.pendingCommunityApproval)&&(identical(other.pendingBusinessVerification, _this.pendingBusinessVerification) || other.pendingBusinessVerification == _this.pendingBusinessVerification)&&(identical(other.pendingJobApproval, _this.pendingJobApproval) || other.pendingJobApproval == _this.pendingJobApproval)&&(identical(other.pendingEventApproval, _this.pendingEventApproval) || other.pendingEventApproval == _this.pendingEventApproval)&&(identical(other.pendingStudentVerification, _this.pendingStudentVerification) || other.pendingStudentVerification == _this.pendingStudentVerification)&&(identical(other.activeToday, _this.activeToday) || other.activeToday == _this.activeToday)&&(identical(other.activeWeek, _this.activeWeek) || other.activeWeek == _this.activeWeek)&&(identical(other.activeMonth, _this.activeMonth) || other.activeMonth == _this.activeMonth)&&const DeepCollectionEquality().equals(other.recentActivity, _this.recentActivity)&&const DeepCollectionEquality().equals(other.newestUsers, _this.newestUsers));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as AdminStatsDto;
  return Object.hash(runtimeType,_this.totalUsers,_this.totalCommunities,_this.totalPosts,_this.totalBusinesses,_this.totalEvents,_this.totalJobs,_this.totalStudents,_this.pendingPosts,_this.pendingCommunityApproval,_this.pendingBusinessVerification,_this.pendingJobApproval,_this.pendingEventApproval,_this.pendingStudentVerification,_this.activeToday,_this.activeWeek,_this.activeMonth,const DeepCollectionEquality().hash(_this.recentActivity),const DeepCollectionEquality().hash(_this.newestUsers));
}

@override
String toString() {
  final _this = this as AdminStatsDto;
  return 'AdminStatsDto(totalUsers: ${_this.totalUsers}, totalCommunities: ${_this.totalCommunities}, totalPosts: ${_this.totalPosts}, totalBusinesses: ${_this.totalBusinesses}, totalEvents: ${_this.totalEvents}, totalJobs: ${_this.totalJobs}, totalStudents: ${_this.totalStudents}, pendingPosts: ${_this.pendingPosts}, pendingCommunityApproval: ${_this.pendingCommunityApproval}, pendingBusinessVerification: ${_this.pendingBusinessVerification}, pendingJobApproval: ${_this.pendingJobApproval}, pendingEventApproval: ${_this.pendingEventApproval}, pendingStudentVerification: ${_this.pendingStudentVerification}, activeToday: ${_this.activeToday}, activeWeek: ${_this.activeWeek}, activeMonth: ${_this.activeMonth}, recentActivity: ${_this.recentActivity}, newestUsers: ${_this.newestUsers})';
}


}

/// @nodoc
abstract mixin class $AdminStatsDtoCopyWith<$Res>  {
  factory $AdminStatsDtoCopyWith(AdminStatsDto value, $Res Function(AdminStatsDto) _then) = _$AdminStatsDtoCopyWithImpl;
@useResult
$Res call({
 int totalUsers, int totalCommunities, int totalPosts, int totalBusinesses, int totalEvents, int totalJobs, int totalStudents, int pendingPosts, int pendingCommunityApproval, int pendingBusinessVerification, int pendingJobApproval, int pendingEventApproval, int pendingStudentVerification, int activeToday, int activeWeek, int activeMonth, List<ActivityItemDto> recentActivity, List<NewMemberDto> newestUsers
});




}
/// @nodoc
class _$AdminStatsDtoCopyWithImpl<$Res>
    implements $AdminStatsDtoCopyWith<$Res> {
  _$AdminStatsDtoCopyWithImpl(this._self, this._then);

  final AdminStatsDto _self;
  final $Res Function(AdminStatsDto) _then;

/// Create a copy of AdminStatsDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? totalUsers = null,Object? totalCommunities = null,Object? totalPosts = null,Object? totalBusinesses = null,Object? totalEvents = null,Object? totalJobs = null,Object? totalStudents = null,Object? pendingPosts = null,Object? pendingCommunityApproval = null,Object? pendingBusinessVerification = null,Object? pendingJobApproval = null,Object? pendingEventApproval = null,Object? pendingStudentVerification = null,Object? activeToday = null,Object? activeWeek = null,Object? activeMonth = null,Object? recentActivity = null,Object? newestUsers = null,}) {
  return _then(AdminStatsDto(
totalUsers: null == totalUsers ? _self.totalUsers : totalUsers // ignore: cast_nullable_to_non_nullable
as int,totalCommunities: null == totalCommunities ? _self.totalCommunities : totalCommunities // ignore: cast_nullable_to_non_nullable
as int,totalPosts: null == totalPosts ? _self.totalPosts : totalPosts // ignore: cast_nullable_to_non_nullable
as int,totalBusinesses: null == totalBusinesses ? _self.totalBusinesses : totalBusinesses // ignore: cast_nullable_to_non_nullable
as int,totalEvents: null == totalEvents ? _self.totalEvents : totalEvents // ignore: cast_nullable_to_non_nullable
as int,totalJobs: null == totalJobs ? _self.totalJobs : totalJobs // ignore: cast_nullable_to_non_nullable
as int,totalStudents: null == totalStudents ? _self.totalStudents : totalStudents // ignore: cast_nullable_to_non_nullable
as int,pendingPosts: null == pendingPosts ? _self.pendingPosts : pendingPosts // ignore: cast_nullable_to_non_nullable
as int,pendingCommunityApproval: null == pendingCommunityApproval ? _self.pendingCommunityApproval : pendingCommunityApproval // ignore: cast_nullable_to_non_nullable
as int,pendingBusinessVerification: null == pendingBusinessVerification ? _self.pendingBusinessVerification : pendingBusinessVerification // ignore: cast_nullable_to_non_nullable
as int,pendingJobApproval: null == pendingJobApproval ? _self.pendingJobApproval : pendingJobApproval // ignore: cast_nullable_to_non_nullable
as int,pendingEventApproval: null == pendingEventApproval ? _self.pendingEventApproval : pendingEventApproval // ignore: cast_nullable_to_non_nullable
as int,pendingStudentVerification: null == pendingStudentVerification ? _self.pendingStudentVerification : pendingStudentVerification // ignore: cast_nullable_to_non_nullable
as int,activeToday: null == activeToday ? _self.activeToday : activeToday // ignore: cast_nullable_to_non_nullable
as int,activeWeek: null == activeWeek ? _self.activeWeek : activeWeek // ignore: cast_nullable_to_non_nullable
as int,activeMonth: null == activeMonth ? _self.activeMonth : activeMonth // ignore: cast_nullable_to_non_nullable
as int,recentActivity: null == recentActivity ? _self.recentActivity : recentActivity // ignore: cast_nullable_to_non_nullable
as List<ActivityItemDto>,newestUsers: null == newestUsers ? _self.newestUsers : newestUsers // ignore: cast_nullable_to_non_nullable
as List<NewMemberDto>,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminStatsDto].
extension AdminStatsDtoPatterns on AdminStatsDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminStatsDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminStatsDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminStatsDto value)  $default,){
final _that = this;
switch (_that) {
case _AdminStatsDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminStatsDto value)?  $default,){
final _that = this;
switch (_that) {
case _AdminStatsDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int totalUsers,  int totalCommunities,  int totalPosts,  int totalBusinesses,  int totalEvents,  int totalJobs,  int totalStudents,  int pendingPosts,  int pendingCommunityApproval,  int pendingBusinessVerification,  int pendingJobApproval,  int pendingEventApproval,  int pendingStudentVerification,  int activeToday,  int activeWeek,  int activeMonth,  List<ActivityItemDto> recentActivity,  List<NewMemberDto> newestUsers)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminStatsDto() when $default != null:
return $default(_that.totalUsers,_that.totalCommunities,_that.totalPosts,_that.totalBusinesses,_that.totalEvents,_that.totalJobs,_that.totalStudents,_that.pendingPosts,_that.pendingCommunityApproval,_that.pendingBusinessVerification,_that.pendingJobApproval,_that.pendingEventApproval,_that.pendingStudentVerification,_that.activeToday,_that.activeWeek,_that.activeMonth,_that.recentActivity,_that.newestUsers);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int totalUsers,  int totalCommunities,  int totalPosts,  int totalBusinesses,  int totalEvents,  int totalJobs,  int totalStudents,  int pendingPosts,  int pendingCommunityApproval,  int pendingBusinessVerification,  int pendingJobApproval,  int pendingEventApproval,  int pendingStudentVerification,  int activeToday,  int activeWeek,  int activeMonth,  List<ActivityItemDto> recentActivity,  List<NewMemberDto> newestUsers)  $default,) {final _that = this;
switch (_that) {
case _AdminStatsDto():
return $default(_that.totalUsers,_that.totalCommunities,_that.totalPosts,_that.totalBusinesses,_that.totalEvents,_that.totalJobs,_that.totalStudents,_that.pendingPosts,_that.pendingCommunityApproval,_that.pendingBusinessVerification,_that.pendingJobApproval,_that.pendingEventApproval,_that.pendingStudentVerification,_that.activeToday,_that.activeWeek,_that.activeMonth,_that.recentActivity,_that.newestUsers);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int totalUsers,  int totalCommunities,  int totalPosts,  int totalBusinesses,  int totalEvents,  int totalJobs,  int totalStudents,  int pendingPosts,  int pendingCommunityApproval,  int pendingBusinessVerification,  int pendingJobApproval,  int pendingEventApproval,  int pendingStudentVerification,  int activeToday,  int activeWeek,  int activeMonth,  List<ActivityItemDto> recentActivity,  List<NewMemberDto> newestUsers)?  $default,) {final _that = this;
switch (_that) {
case _AdminStatsDto() when $default != null:
return $default(_that.totalUsers,_that.totalCommunities,_that.totalPosts,_that.totalBusinesses,_that.totalEvents,_that.totalJobs,_that.totalStudents,_that.pendingPosts,_that.pendingCommunityApproval,_that.pendingBusinessVerification,_that.pendingJobApproval,_that.pendingEventApproval,_that.pendingStudentVerification,_that.activeToday,_that.activeWeek,_that.activeMonth,_that.recentActivity,_that.newestUsers);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AdminStatsDto extends AdminStatsDto {
  const _AdminStatsDto({this.totalUsers = 0, this.totalCommunities = 0, this.totalPosts = 0, this.totalBusinesses = 0, this.totalEvents = 0, this.totalJobs = 0, this.totalStudents = 0, this.pendingPosts = 0, this.pendingCommunityApproval = 0, this.pendingBusinessVerification = 0, this.pendingJobApproval = 0, this.pendingEventApproval = 0, this.pendingStudentVerification = 0, this.activeToday = 0, this.activeWeek = 0, this.activeMonth = 0,  List<ActivityItemDto> recentActivity = const [],  List<NewMemberDto> newestUsers = const []}): _recentActivity = recentActivity,_newestUsers = newestUsers,super._();
  factory _AdminStatsDto.fromJson(Map<String, dynamic> json) => _$AdminStatsDtoFromJson(json);

@override@JsonKey() final  int totalUsers;
@override@JsonKey() final  int totalCommunities;
@override@JsonKey() final  int totalPosts;
@override@JsonKey() final  int totalBusinesses;
@override@JsonKey() final  int totalEvents;
@override@JsonKey() final  int totalJobs;
@override@JsonKey() final  int totalStudents;
@override@JsonKey() final  int pendingPosts;
@override@JsonKey() final  int pendingCommunityApproval;
@override@JsonKey() final  int pendingBusinessVerification;
@override@JsonKey() final  int pendingJobApproval;
@override@JsonKey() final  int pendingEventApproval;
@override@JsonKey() final  int pendingStudentVerification;
@override@JsonKey() final  int activeToday;
@override@JsonKey() final  int activeWeek;
@override@JsonKey() final  int activeMonth;
 final  List<ActivityItemDto> _recentActivity;
@override@JsonKey() List<ActivityItemDto> get recentActivity {
  if (_recentActivity is EqualUnmodifiableListView) return _recentActivity;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_recentActivity);
}

 final  List<NewMemberDto> _newestUsers;
@override@JsonKey() List<NewMemberDto> get newestUsers {
  if (_newestUsers is EqualUnmodifiableListView) return _newestUsers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_newestUsers);
}


/// Create a copy of AdminStatsDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminStatsDtoCopyWith<_AdminStatsDto> get copyWith => __$AdminStatsDtoCopyWithImpl<_AdminStatsDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AdminStatsDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminStatsDto&&(identical(other.totalUsers, totalUsers) || other.totalUsers == totalUsers)&&(identical(other.totalCommunities, totalCommunities) || other.totalCommunities == totalCommunities)&&(identical(other.totalPosts, totalPosts) || other.totalPosts == totalPosts)&&(identical(other.totalBusinesses, totalBusinesses) || other.totalBusinesses == totalBusinesses)&&(identical(other.totalEvents, totalEvents) || other.totalEvents == totalEvents)&&(identical(other.totalJobs, totalJobs) || other.totalJobs == totalJobs)&&(identical(other.totalStudents, totalStudents) || other.totalStudents == totalStudents)&&(identical(other.pendingPosts, pendingPosts) || other.pendingPosts == pendingPosts)&&(identical(other.pendingCommunityApproval, pendingCommunityApproval) || other.pendingCommunityApproval == pendingCommunityApproval)&&(identical(other.pendingBusinessVerification, pendingBusinessVerification) || other.pendingBusinessVerification == pendingBusinessVerification)&&(identical(other.pendingJobApproval, pendingJobApproval) || other.pendingJobApproval == pendingJobApproval)&&(identical(other.pendingEventApproval, pendingEventApproval) || other.pendingEventApproval == pendingEventApproval)&&(identical(other.pendingStudentVerification, pendingStudentVerification) || other.pendingStudentVerification == pendingStudentVerification)&&(identical(other.activeToday, activeToday) || other.activeToday == activeToday)&&(identical(other.activeWeek, activeWeek) || other.activeWeek == activeWeek)&&(identical(other.activeMonth, activeMonth) || other.activeMonth == activeMonth)&&const DeepCollectionEquality().equals(other.recentActivity, _recentActivity)&&const DeepCollectionEquality().equals(other.newestUsers, _newestUsers));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,totalUsers,totalCommunities,totalPosts,totalBusinesses,totalEvents,totalJobs,totalStudents,pendingPosts,pendingCommunityApproval,pendingBusinessVerification,pendingJobApproval,pendingEventApproval,pendingStudentVerification,activeToday,activeWeek,activeMonth,const DeepCollectionEquality().hash(_recentActivity),const DeepCollectionEquality().hash(_newestUsers));
}

@override
String toString() {
    return 'AdminStatsDto(totalUsers: $totalUsers, totalCommunities: $totalCommunities, totalPosts: $totalPosts, totalBusinesses: $totalBusinesses, totalEvents: $totalEvents, totalJobs: $totalJobs, totalStudents: $totalStudents, pendingPosts: $pendingPosts, pendingCommunityApproval: $pendingCommunityApproval, pendingBusinessVerification: $pendingBusinessVerification, pendingJobApproval: $pendingJobApproval, pendingEventApproval: $pendingEventApproval, pendingStudentVerification: $pendingStudentVerification, activeToday: $activeToday, activeWeek: $activeWeek, activeMonth: $activeMonth, recentActivity: $recentActivity, newestUsers: $newestUsers)';
}


}

/// @nodoc
abstract mixin class _$AdminStatsDtoCopyWith<$Res> implements $AdminStatsDtoCopyWith<$Res> {
  factory _$AdminStatsDtoCopyWith(_AdminStatsDto value, $Res Function(_AdminStatsDto) _then) = __$AdminStatsDtoCopyWithImpl;
@override @useResult
$Res call({
 int totalUsers, int totalCommunities, int totalPosts, int totalBusinesses, int totalEvents, int totalJobs, int totalStudents, int pendingPosts, int pendingCommunityApproval, int pendingBusinessVerification, int pendingJobApproval, int pendingEventApproval, int pendingStudentVerification, int activeToday, int activeWeek, int activeMonth, List<ActivityItemDto> recentActivity, List<NewMemberDto> newestUsers
});




}
/// @nodoc
class __$AdminStatsDtoCopyWithImpl<$Res>
    implements _$AdminStatsDtoCopyWith<$Res> {
  __$AdminStatsDtoCopyWithImpl(this._self, this._then);

  final _AdminStatsDto _self;
  final $Res Function(_AdminStatsDto) _then;

/// Create a copy of AdminStatsDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? totalUsers = null,Object? totalCommunities = null,Object? totalPosts = null,Object? totalBusinesses = null,Object? totalEvents = null,Object? totalJobs = null,Object? totalStudents = null,Object? pendingPosts = null,Object? pendingCommunityApproval = null,Object? pendingBusinessVerification = null,Object? pendingJobApproval = null,Object? pendingEventApproval = null,Object? pendingStudentVerification = null,Object? activeToday = null,Object? activeWeek = null,Object? activeMonth = null,Object? recentActivity = null,Object? newestUsers = null,}) {
  return _then(_AdminStatsDto(
totalUsers: null == totalUsers ? _self.totalUsers : totalUsers // ignore: cast_nullable_to_non_nullable
as int,totalCommunities: null == totalCommunities ? _self.totalCommunities : totalCommunities // ignore: cast_nullable_to_non_nullable
as int,totalPosts: null == totalPosts ? _self.totalPosts : totalPosts // ignore: cast_nullable_to_non_nullable
as int,totalBusinesses: null == totalBusinesses ? _self.totalBusinesses : totalBusinesses // ignore: cast_nullable_to_non_nullable
as int,totalEvents: null == totalEvents ? _self.totalEvents : totalEvents // ignore: cast_nullable_to_non_nullable
as int,totalJobs: null == totalJobs ? _self.totalJobs : totalJobs // ignore: cast_nullable_to_non_nullable
as int,totalStudents: null == totalStudents ? _self.totalStudents : totalStudents // ignore: cast_nullable_to_non_nullable
as int,pendingPosts: null == pendingPosts ? _self.pendingPosts : pendingPosts // ignore: cast_nullable_to_non_nullable
as int,pendingCommunityApproval: null == pendingCommunityApproval ? _self.pendingCommunityApproval : pendingCommunityApproval // ignore: cast_nullable_to_non_nullable
as int,pendingBusinessVerification: null == pendingBusinessVerification ? _self.pendingBusinessVerification : pendingBusinessVerification // ignore: cast_nullable_to_non_nullable
as int,pendingJobApproval: null == pendingJobApproval ? _self.pendingJobApproval : pendingJobApproval // ignore: cast_nullable_to_non_nullable
as int,pendingEventApproval: null == pendingEventApproval ? _self.pendingEventApproval : pendingEventApproval // ignore: cast_nullable_to_non_nullable
as int,pendingStudentVerification: null == pendingStudentVerification ? _self.pendingStudentVerification : pendingStudentVerification // ignore: cast_nullable_to_non_nullable
as int,activeToday: null == activeToday ? _self.activeToday : activeToday // ignore: cast_nullable_to_non_nullable
as int,activeWeek: null == activeWeek ? _self.activeWeek : activeWeek // ignore: cast_nullable_to_non_nullable
as int,activeMonth: null == activeMonth ? _self.activeMonth : activeMonth // ignore: cast_nullable_to_non_nullable
as int,recentActivity: null == recentActivity ? _self._recentActivity : recentActivity // ignore: cast_nullable_to_non_nullable
as List<ActivityItemDto>,newestUsers: null == newestUsers ? _self._newestUsers : newestUsers // ignore: cast_nullable_to_non_nullable
as List<NewMemberDto>,
  ));
}


}


/// @nodoc
mixin _$ActivityItemDto {

 String get type; String get message; String? get userName; String? get createdAt;
/// Create a copy of ActivityItemDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ActivityItemDtoCopyWith<ActivityItemDto> get copyWith => _$ActivityItemDtoCopyWithImpl<ActivityItemDto>(this as ActivityItemDto, _$identity);

  /// Serializes this ActivityItemDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ActivityItemDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ActivityItemDto&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.message, _this.message) || other.message == _this.message)&&(identical(other.userName, _this.userName) || other.userName == _this.userName)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ActivityItemDto;
  return Object.hash(runtimeType,_this.type,_this.message,_this.userName,_this.createdAt);
}

@override
String toString() {
  final _this = this as ActivityItemDto;
  return 'ActivityItemDto(type: ${_this.type}, message: ${_this.message}, userName: ${_this.userName}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $ActivityItemDtoCopyWith<$Res>  {
  factory $ActivityItemDtoCopyWith(ActivityItemDto value, $Res Function(ActivityItemDto) _then) = _$ActivityItemDtoCopyWithImpl;
@useResult
$Res call({
 String type, String message, String? userName, String? createdAt
});




}
/// @nodoc
class _$ActivityItemDtoCopyWithImpl<$Res>
    implements $ActivityItemDtoCopyWith<$Res> {
  _$ActivityItemDtoCopyWithImpl(this._self, this._then);

  final ActivityItemDto _self;
  final $Res Function(ActivityItemDto) _then;

/// Create a copy of ActivityItemDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? type = null,Object? message = null,Object? userName = freezed,Object? createdAt = freezed,}) {
  return _then(ActivityItemDto(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,userName: freezed == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [ActivityItemDto].
extension ActivityItemDtoPatterns on ActivityItemDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ActivityItemDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ActivityItemDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ActivityItemDto value)  $default,){
final _that = this;
switch (_that) {
case _ActivityItemDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ActivityItemDto value)?  $default,){
final _that = this;
switch (_that) {
case _ActivityItemDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String type,  String message,  String? userName,  String? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ActivityItemDto() when $default != null:
return $default(_that.type,_that.message,_that.userName,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String type,  String message,  String? userName,  String? createdAt)  $default,) {final _that = this;
switch (_that) {
case _ActivityItemDto():
return $default(_that.type,_that.message,_that.userName,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String type,  String message,  String? userName,  String? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _ActivityItemDto() when $default != null:
return $default(_that.type,_that.message,_that.userName,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ActivityItemDto extends ActivityItemDto {
  const _ActivityItemDto({this.type = '', this.message = '', this.userName, this.createdAt}): super._();
  factory _ActivityItemDto.fromJson(Map<String, dynamic> json) => _$ActivityItemDtoFromJson(json);

@override@JsonKey() final  String type;
@override@JsonKey() final  String message;
@override final  String? userName;
@override final  String? createdAt;

/// Create a copy of ActivityItemDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ActivityItemDtoCopyWith<_ActivityItemDto> get copyWith => __$ActivityItemDtoCopyWithImpl<_ActivityItemDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ActivityItemDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ActivityItemDto&&(identical(other.type, type) || other.type == type)&&(identical(other.message, message) || other.message == message)&&(identical(other.userName, userName) || other.userName == userName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,type,message,userName,createdAt);
}

@override
String toString() {
    return 'ActivityItemDto(type: $type, message: $message, userName: $userName, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$ActivityItemDtoCopyWith<$Res> implements $ActivityItemDtoCopyWith<$Res> {
  factory _$ActivityItemDtoCopyWith(_ActivityItemDto value, $Res Function(_ActivityItemDto) _then) = __$ActivityItemDtoCopyWithImpl;
@override @useResult
$Res call({
 String type, String message, String? userName, String? createdAt
});




}
/// @nodoc
class __$ActivityItemDtoCopyWithImpl<$Res>
    implements _$ActivityItemDtoCopyWith<$Res> {
  __$ActivityItemDtoCopyWithImpl(this._self, this._then);

  final _ActivityItemDto _self;
  final $Res Function(_ActivityItemDto) _then;

/// Create a copy of ActivityItemDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? type = null,Object? message = null,Object? userName = freezed,Object? createdAt = freezed,}) {
  return _then(_ActivityItemDto(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,userName: freezed == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$NewMemberDto {

 String get id; String? get displayName; String? get userName; String? get createdAt;
/// Create a copy of NewMemberDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NewMemberDtoCopyWith<NewMemberDto> get copyWith => _$NewMemberDtoCopyWithImpl<NewMemberDto>(this as NewMemberDto, _$identity);

  /// Serializes this NewMemberDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as NewMemberDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NewMemberDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.userName, _this.userName) || other.userName == _this.userName)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as NewMemberDto;
  return Object.hash(runtimeType,_this.id,_this.displayName,_this.userName,_this.createdAt);
}

@override
String toString() {
  final _this = this as NewMemberDto;
  return 'NewMemberDto(id: ${_this.id}, displayName: ${_this.displayName}, userName: ${_this.userName}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $NewMemberDtoCopyWith<$Res>  {
  factory $NewMemberDtoCopyWith(NewMemberDto value, $Res Function(NewMemberDto) _then) = _$NewMemberDtoCopyWithImpl;
@useResult
$Res call({
 String id, String? displayName, String? userName, String? createdAt
});




}
/// @nodoc
class _$NewMemberDtoCopyWithImpl<$Res>
    implements $NewMemberDtoCopyWith<$Res> {
  _$NewMemberDtoCopyWithImpl(this._self, this._then);

  final NewMemberDto _self;
  final $Res Function(NewMemberDto) _then;

/// Create a copy of NewMemberDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? displayName = freezed,Object? userName = freezed,Object? createdAt = freezed,}) {
  return _then(NewMemberDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: freezed == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String?,userName: freezed == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [NewMemberDto].
extension NewMemberDtoPatterns on NewMemberDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NewMemberDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NewMemberDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NewMemberDto value)  $default,){
final _that = this;
switch (_that) {
case _NewMemberDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NewMemberDto value)?  $default,){
final _that = this;
switch (_that) {
case _NewMemberDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String? displayName,  String? userName,  String? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NewMemberDto() when $default != null:
return $default(_that.id,_that.displayName,_that.userName,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String? displayName,  String? userName,  String? createdAt)  $default,) {final _that = this;
switch (_that) {
case _NewMemberDto():
return $default(_that.id,_that.displayName,_that.userName,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String? displayName,  String? userName,  String? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _NewMemberDto() when $default != null:
return $default(_that.id,_that.displayName,_that.userName,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _NewMemberDto extends NewMemberDto {
  const _NewMemberDto({required this.id, this.displayName, this.userName, this.createdAt}): super._();
  factory _NewMemberDto.fromJson(Map<String, dynamic> json) => _$NewMemberDtoFromJson(json);

@override final  String id;
@override final  String? displayName;
@override final  String? userName;
@override final  String? createdAt;

/// Create a copy of NewMemberDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NewMemberDtoCopyWith<_NewMemberDto> get copyWith => __$NewMemberDtoCopyWithImpl<_NewMemberDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$NewMemberDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _NewMemberDto&&(identical(other.id, id) || other.id == id)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.userName, userName) || other.userName == userName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,displayName,userName,createdAt);
}

@override
String toString() {
    return 'NewMemberDto(id: $id, displayName: $displayName, userName: $userName, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$NewMemberDtoCopyWith<$Res> implements $NewMemberDtoCopyWith<$Res> {
  factory _$NewMemberDtoCopyWith(_NewMemberDto value, $Res Function(_NewMemberDto) _then) = __$NewMemberDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String? displayName, String? userName, String? createdAt
});




}
/// @nodoc
class __$NewMemberDtoCopyWithImpl<$Res>
    implements _$NewMemberDtoCopyWith<$Res> {
  __$NewMemberDtoCopyWithImpl(this._self, this._then);

  final _NewMemberDto _self;
  final $Res Function(_NewMemberDto) _then;

/// Create a copy of NewMemberDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? displayName = freezed,Object? userName = freezed,Object? createdAt = freezed,}) {
  return _then(_NewMemberDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: freezed == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String?,userName: freezed == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$GrowthChartDto {

 List<String> get labels; List<int> get users; List<int> get communities; List<int> get posts; int get eventsUpcoming; int get eventsPast30d; int get businessActive; int get businessTotal; int get jobActive; int get jobTotal;
/// Create a copy of GrowthChartDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GrowthChartDtoCopyWith<GrowthChartDto> get copyWith => _$GrowthChartDtoCopyWithImpl<GrowthChartDto>(this as GrowthChartDto, _$identity);

  /// Serializes this GrowthChartDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as GrowthChartDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GrowthChartDto&&const DeepCollectionEquality().equals(other.labels, _this.labels)&&const DeepCollectionEquality().equals(other.users, _this.users)&&const DeepCollectionEquality().equals(other.communities, _this.communities)&&const DeepCollectionEquality().equals(other.posts, _this.posts)&&(identical(other.eventsUpcoming, _this.eventsUpcoming) || other.eventsUpcoming == _this.eventsUpcoming)&&(identical(other.eventsPast30d, _this.eventsPast30d) || other.eventsPast30d == _this.eventsPast30d)&&(identical(other.businessActive, _this.businessActive) || other.businessActive == _this.businessActive)&&(identical(other.businessTotal, _this.businessTotal) || other.businessTotal == _this.businessTotal)&&(identical(other.jobActive, _this.jobActive) || other.jobActive == _this.jobActive)&&(identical(other.jobTotal, _this.jobTotal) || other.jobTotal == _this.jobTotal));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as GrowthChartDto;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.labels),const DeepCollectionEquality().hash(_this.users),const DeepCollectionEquality().hash(_this.communities),const DeepCollectionEquality().hash(_this.posts),_this.eventsUpcoming,_this.eventsPast30d,_this.businessActive,_this.businessTotal,_this.jobActive,_this.jobTotal);
}

@override
String toString() {
  final _this = this as GrowthChartDto;
  return 'GrowthChartDto(labels: ${_this.labels}, users: ${_this.users}, communities: ${_this.communities}, posts: ${_this.posts}, eventsUpcoming: ${_this.eventsUpcoming}, eventsPast30d: ${_this.eventsPast30d}, businessActive: ${_this.businessActive}, businessTotal: ${_this.businessTotal}, jobActive: ${_this.jobActive}, jobTotal: ${_this.jobTotal})';
}


}

/// @nodoc
abstract mixin class $GrowthChartDtoCopyWith<$Res>  {
  factory $GrowthChartDtoCopyWith(GrowthChartDto value, $Res Function(GrowthChartDto) _then) = _$GrowthChartDtoCopyWithImpl;
@useResult
$Res call({
 List<String> labels, List<int> users, List<int> communities, List<int> posts, int eventsUpcoming, int eventsPast30d, int businessActive, int businessTotal, int jobActive, int jobTotal
});




}
/// @nodoc
class _$GrowthChartDtoCopyWithImpl<$Res>
    implements $GrowthChartDtoCopyWith<$Res> {
  _$GrowthChartDtoCopyWithImpl(this._self, this._then);

  final GrowthChartDto _self;
  final $Res Function(GrowthChartDto) _then;

/// Create a copy of GrowthChartDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? labels = null,Object? users = null,Object? communities = null,Object? posts = null,Object? eventsUpcoming = null,Object? eventsPast30d = null,Object? businessActive = null,Object? businessTotal = null,Object? jobActive = null,Object? jobTotal = null,}) {
  return _then(GrowthChartDto(
labels: null == labels ? _self.labels : labels // ignore: cast_nullable_to_non_nullable
as List<String>,users: null == users ? _self.users : users // ignore: cast_nullable_to_non_nullable
as List<int>,communities: null == communities ? _self.communities : communities // ignore: cast_nullable_to_non_nullable
as List<int>,posts: null == posts ? _self.posts : posts // ignore: cast_nullable_to_non_nullable
as List<int>,eventsUpcoming: null == eventsUpcoming ? _self.eventsUpcoming : eventsUpcoming // ignore: cast_nullable_to_non_nullable
as int,eventsPast30d: null == eventsPast30d ? _self.eventsPast30d : eventsPast30d // ignore: cast_nullable_to_non_nullable
as int,businessActive: null == businessActive ? _self.businessActive : businessActive // ignore: cast_nullable_to_non_nullable
as int,businessTotal: null == businessTotal ? _self.businessTotal : businessTotal // ignore: cast_nullable_to_non_nullable
as int,jobActive: null == jobActive ? _self.jobActive : jobActive // ignore: cast_nullable_to_non_nullable
as int,jobTotal: null == jobTotal ? _self.jobTotal : jobTotal // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [GrowthChartDto].
extension GrowthChartDtoPatterns on GrowthChartDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GrowthChartDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GrowthChartDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GrowthChartDto value)  $default,){
final _that = this;
switch (_that) {
case _GrowthChartDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GrowthChartDto value)?  $default,){
final _that = this;
switch (_that) {
case _GrowthChartDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<String> labels,  List<int> users,  List<int> communities,  List<int> posts,  int eventsUpcoming,  int eventsPast30d,  int businessActive,  int businessTotal,  int jobActive,  int jobTotal)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GrowthChartDto() when $default != null:
return $default(_that.labels,_that.users,_that.communities,_that.posts,_that.eventsUpcoming,_that.eventsPast30d,_that.businessActive,_that.businessTotal,_that.jobActive,_that.jobTotal);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<String> labels,  List<int> users,  List<int> communities,  List<int> posts,  int eventsUpcoming,  int eventsPast30d,  int businessActive,  int businessTotal,  int jobActive,  int jobTotal)  $default,) {final _that = this;
switch (_that) {
case _GrowthChartDto():
return $default(_that.labels,_that.users,_that.communities,_that.posts,_that.eventsUpcoming,_that.eventsPast30d,_that.businessActive,_that.businessTotal,_that.jobActive,_that.jobTotal);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<String> labels,  List<int> users,  List<int> communities,  List<int> posts,  int eventsUpcoming,  int eventsPast30d,  int businessActive,  int businessTotal,  int jobActive,  int jobTotal)?  $default,) {final _that = this;
switch (_that) {
case _GrowthChartDto() when $default != null:
return $default(_that.labels,_that.users,_that.communities,_that.posts,_that.eventsUpcoming,_that.eventsPast30d,_that.businessActive,_that.businessTotal,_that.jobActive,_that.jobTotal);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GrowthChartDto extends GrowthChartDto {
  const _GrowthChartDto({ List<String> labels = const [],  List<int> users = const [],  List<int> communities = const [],  List<int> posts = const [], this.eventsUpcoming = 0, this.eventsPast30d = 0, this.businessActive = 0, this.businessTotal = 0, this.jobActive = 0, this.jobTotal = 0}): _labels = labels,_users = users,_communities = communities,_posts = posts,super._();
  factory _GrowthChartDto.fromJson(Map<String, dynamic> json) => _$GrowthChartDtoFromJson(json);

 final  List<String> _labels;
@override@JsonKey() List<String> get labels {
  if (_labels is EqualUnmodifiableListView) return _labels;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_labels);
}

 final  List<int> _users;
@override@JsonKey() List<int> get users {
  if (_users is EqualUnmodifiableListView) return _users;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_users);
}

 final  List<int> _communities;
@override@JsonKey() List<int> get communities {
  if (_communities is EqualUnmodifiableListView) return _communities;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_communities);
}

 final  List<int> _posts;
@override@JsonKey() List<int> get posts {
  if (_posts is EqualUnmodifiableListView) return _posts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_posts);
}

@override@JsonKey() final  int eventsUpcoming;
@override@JsonKey() final  int eventsPast30d;
@override@JsonKey() final  int businessActive;
@override@JsonKey() final  int businessTotal;
@override@JsonKey() final  int jobActive;
@override@JsonKey() final  int jobTotal;

/// Create a copy of GrowthChartDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GrowthChartDtoCopyWith<_GrowthChartDto> get copyWith => __$GrowthChartDtoCopyWithImpl<_GrowthChartDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GrowthChartDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GrowthChartDto&&const DeepCollectionEquality().equals(other.labels, _labels)&&const DeepCollectionEquality().equals(other.users, _users)&&const DeepCollectionEquality().equals(other.communities, _communities)&&const DeepCollectionEquality().equals(other.posts, _posts)&&(identical(other.eventsUpcoming, eventsUpcoming) || other.eventsUpcoming == eventsUpcoming)&&(identical(other.eventsPast30d, eventsPast30d) || other.eventsPast30d == eventsPast30d)&&(identical(other.businessActive, businessActive) || other.businessActive == businessActive)&&(identical(other.businessTotal, businessTotal) || other.businessTotal == businessTotal)&&(identical(other.jobActive, jobActive) || other.jobActive == jobActive)&&(identical(other.jobTotal, jobTotal) || other.jobTotal == jobTotal));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_labels),const DeepCollectionEquality().hash(_users),const DeepCollectionEquality().hash(_communities),const DeepCollectionEquality().hash(_posts),eventsUpcoming,eventsPast30d,businessActive,businessTotal,jobActive,jobTotal);
}

@override
String toString() {
    return 'GrowthChartDto(labels: $labels, users: $users, communities: $communities, posts: $posts, eventsUpcoming: $eventsUpcoming, eventsPast30d: $eventsPast30d, businessActive: $businessActive, businessTotal: $businessTotal, jobActive: $jobActive, jobTotal: $jobTotal)';
}


}

/// @nodoc
abstract mixin class _$GrowthChartDtoCopyWith<$Res> implements $GrowthChartDtoCopyWith<$Res> {
  factory _$GrowthChartDtoCopyWith(_GrowthChartDto value, $Res Function(_GrowthChartDto) _then) = __$GrowthChartDtoCopyWithImpl;
@override @useResult
$Res call({
 List<String> labels, List<int> users, List<int> communities, List<int> posts, int eventsUpcoming, int eventsPast30d, int businessActive, int businessTotal, int jobActive, int jobTotal
});




}
/// @nodoc
class __$GrowthChartDtoCopyWithImpl<$Res>
    implements _$GrowthChartDtoCopyWith<$Res> {
  __$GrowthChartDtoCopyWithImpl(this._self, this._then);

  final _GrowthChartDto _self;
  final $Res Function(_GrowthChartDto) _then;

/// Create a copy of GrowthChartDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? labels = null,Object? users = null,Object? communities = null,Object? posts = null,Object? eventsUpcoming = null,Object? eventsPast30d = null,Object? businessActive = null,Object? businessTotal = null,Object? jobActive = null,Object? jobTotal = null,}) {
  return _then(_GrowthChartDto(
labels: null == labels ? _self._labels : labels // ignore: cast_nullable_to_non_nullable
as List<String>,users: null == users ? _self._users : users // ignore: cast_nullable_to_non_nullable
as List<int>,communities: null == communities ? _self._communities : communities // ignore: cast_nullable_to_non_nullable
as List<int>,posts: null == posts ? _self._posts : posts // ignore: cast_nullable_to_non_nullable
as List<int>,eventsUpcoming: null == eventsUpcoming ? _self.eventsUpcoming : eventsUpcoming // ignore: cast_nullable_to_non_nullable
as int,eventsPast30d: null == eventsPast30d ? _self.eventsPast30d : eventsPast30d // ignore: cast_nullable_to_non_nullable
as int,businessActive: null == businessActive ? _self.businessActive : businessActive // ignore: cast_nullable_to_non_nullable
as int,businessTotal: null == businessTotal ? _self.businessTotal : businessTotal // ignore: cast_nullable_to_non_nullable
as int,jobActive: null == jobActive ? _self.jobActive : jobActive // ignore: cast_nullable_to_non_nullable
as int,jobTotal: null == jobTotal ? _self.jobTotal : jobTotal // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$CommunityAnalyticsDto {

 int get total; int get totalMembers;
/// Create a copy of CommunityAnalyticsDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityAnalyticsDtoCopyWith<CommunityAnalyticsDto> get copyWith => _$CommunityAnalyticsDtoCopyWithImpl<CommunityAnalyticsDto>(this as CommunityAnalyticsDto, _$identity);

  /// Serializes this CommunityAnalyticsDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CommunityAnalyticsDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityAnalyticsDto&&(identical(other.total, _this.total) || other.total == _this.total)&&(identical(other.totalMembers, _this.totalMembers) || other.totalMembers == _this.totalMembers));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CommunityAnalyticsDto;
  return Object.hash(runtimeType,_this.total,_this.totalMembers);
}

@override
String toString() {
  final _this = this as CommunityAnalyticsDto;
  return 'CommunityAnalyticsDto(total: ${_this.total}, totalMembers: ${_this.totalMembers})';
}


}

/// @nodoc
abstract mixin class $CommunityAnalyticsDtoCopyWith<$Res>  {
  factory $CommunityAnalyticsDtoCopyWith(CommunityAnalyticsDto value, $Res Function(CommunityAnalyticsDto) _then) = _$CommunityAnalyticsDtoCopyWithImpl;
@useResult
$Res call({
 int total, int totalMembers
});




}
/// @nodoc
class _$CommunityAnalyticsDtoCopyWithImpl<$Res>
    implements $CommunityAnalyticsDtoCopyWith<$Res> {
  _$CommunityAnalyticsDtoCopyWithImpl(this._self, this._then);

  final CommunityAnalyticsDto _self;
  final $Res Function(CommunityAnalyticsDto) _then;

/// Create a copy of CommunityAnalyticsDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? total = null,Object? totalMembers = null,}) {
  return _then(CommunityAnalyticsDto(
total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,totalMembers: null == totalMembers ? _self.totalMembers : totalMembers // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [CommunityAnalyticsDto].
extension CommunityAnalyticsDtoPatterns on CommunityAnalyticsDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityAnalyticsDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityAnalyticsDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityAnalyticsDto value)  $default,){
final _that = this;
switch (_that) {
case _CommunityAnalyticsDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityAnalyticsDto value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityAnalyticsDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int total,  int totalMembers)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunityAnalyticsDto() when $default != null:
return $default(_that.total,_that.totalMembers);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int total,  int totalMembers)  $default,) {final _that = this;
switch (_that) {
case _CommunityAnalyticsDto():
return $default(_that.total,_that.totalMembers);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int total,  int totalMembers)?  $default,) {final _that = this;
switch (_that) {
case _CommunityAnalyticsDto() when $default != null:
return $default(_that.total,_that.totalMembers);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunityAnalyticsDto extends CommunityAnalyticsDto {
  const _CommunityAnalyticsDto({this.total = 0, this.totalMembers = 0}): super._();
  factory _CommunityAnalyticsDto.fromJson(Map<String, dynamic> json) => _$CommunityAnalyticsDtoFromJson(json);

@override@JsonKey() final  int total;
@override@JsonKey() final  int totalMembers;

/// Create a copy of CommunityAnalyticsDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityAnalyticsDtoCopyWith<_CommunityAnalyticsDto> get copyWith => __$CommunityAnalyticsDtoCopyWithImpl<_CommunityAnalyticsDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunityAnalyticsDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityAnalyticsDto&&(identical(other.total, total) || other.total == total)&&(identical(other.totalMembers, totalMembers) || other.totalMembers == totalMembers));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,total,totalMembers);
}

@override
String toString() {
    return 'CommunityAnalyticsDto(total: $total, totalMembers: $totalMembers)';
}


}

/// @nodoc
abstract mixin class _$CommunityAnalyticsDtoCopyWith<$Res> implements $CommunityAnalyticsDtoCopyWith<$Res> {
  factory _$CommunityAnalyticsDtoCopyWith(_CommunityAnalyticsDto value, $Res Function(_CommunityAnalyticsDto) _then) = __$CommunityAnalyticsDtoCopyWithImpl;
@override @useResult
$Res call({
 int total, int totalMembers
});




}
/// @nodoc
class __$CommunityAnalyticsDtoCopyWithImpl<$Res>
    implements _$CommunityAnalyticsDtoCopyWith<$Res> {
  __$CommunityAnalyticsDtoCopyWithImpl(this._self, this._then);

  final _CommunityAnalyticsDto _self;
  final $Res Function(_CommunityAnalyticsDto) _then;

/// Create a copy of CommunityAnalyticsDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? total = null,Object? totalMembers = null,}) {
  return _then(_CommunityAnalyticsDto(
total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,totalMembers: null == totalMembers ? _self.totalMembers : totalMembers // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$AuditLogDto {

 String get id; String get action; String? get resource; String? get resourceId; Object? get metadata; String? get createdAt; AuditActorDto? get actor;
/// Create a copy of AuditLogDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AuditLogDtoCopyWith<AuditLogDto> get copyWith => _$AuditLogDtoCopyWithImpl<AuditLogDto>(this as AuditLogDto, _$identity);

  /// Serializes this AuditLogDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as AuditLogDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuditLogDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.action, _this.action) || other.action == _this.action)&&(identical(other.resource, _this.resource) || other.resource == _this.resource)&&(identical(other.resourceId, _this.resourceId) || other.resourceId == _this.resourceId)&&const DeepCollectionEquality().equals(other.metadata, _this.metadata)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.actor, _this.actor) || other.actor == _this.actor));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as AuditLogDto;
  return Object.hash(runtimeType,_this.id,_this.action,_this.resource,_this.resourceId,const DeepCollectionEquality().hash(_this.metadata),_this.createdAt,_this.actor);
}

@override
String toString() {
  final _this = this as AuditLogDto;
  return 'AuditLogDto(id: ${_this.id}, action: ${_this.action}, resource: ${_this.resource}, resourceId: ${_this.resourceId}, metadata: ${_this.metadata}, createdAt: ${_this.createdAt}, actor: ${_this.actor})';
}


}

/// @nodoc
abstract mixin class $AuditLogDtoCopyWith<$Res>  {
  factory $AuditLogDtoCopyWith(AuditLogDto value, $Res Function(AuditLogDto) _then) = _$AuditLogDtoCopyWithImpl;
@useResult
$Res call({
 String id, String action, String? resource, String? resourceId, Object? metadata, String? createdAt, AuditActorDto? actor
});


$AuditActorDtoCopyWith<$Res>? get actor;

}
/// @nodoc
class _$AuditLogDtoCopyWithImpl<$Res>
    implements $AuditLogDtoCopyWith<$Res> {
  _$AuditLogDtoCopyWithImpl(this._self, this._then);

  final AuditLogDto _self;
  final $Res Function(AuditLogDto) _then;

/// Create a copy of AuditLogDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? action = null,Object? resource = freezed,Object? resourceId = freezed,Object? metadata = freezed,Object? createdAt = freezed,Object? actor = freezed,}) {
  return _then(AuditLogDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,resource: freezed == resource ? _self.resource : resource // ignore: cast_nullable_to_non_nullable
as String?,resourceId: freezed == resourceId ? _self.resourceId : resourceId // ignore: cast_nullable_to_non_nullable
as String?,metadata: freezed == metadata ? _self.metadata : metadata ,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,actor: freezed == actor ? _self.actor : actor // ignore: cast_nullable_to_non_nullable
as AuditActorDto?,
  ));
}
/// Create a copy of AuditLogDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AuditActorDtoCopyWith<$Res>? get actor {
    if (_self.actor == null) {
    return null;
  }

  return $AuditActorDtoCopyWith<$Res>(_self.actor!, (value) {
    return _then(_self.copyWith(actor: value));
  });
}
}


/// Adds pattern-matching-related methods to [AuditLogDto].
extension AuditLogDtoPatterns on AuditLogDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AuditLogDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AuditLogDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AuditLogDto value)  $default,){
final _that = this;
switch (_that) {
case _AuditLogDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AuditLogDto value)?  $default,){
final _that = this;
switch (_that) {
case _AuditLogDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String action,  String? resource,  String? resourceId,  Object? metadata,  String? createdAt,  AuditActorDto? actor)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AuditLogDto() when $default != null:
return $default(_that.id,_that.action,_that.resource,_that.resourceId,_that.metadata,_that.createdAt,_that.actor);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String action,  String? resource,  String? resourceId,  Object? metadata,  String? createdAt,  AuditActorDto? actor)  $default,) {final _that = this;
switch (_that) {
case _AuditLogDto():
return $default(_that.id,_that.action,_that.resource,_that.resourceId,_that.metadata,_that.createdAt,_that.actor);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String action,  String? resource,  String? resourceId,  Object? metadata,  String? createdAt,  AuditActorDto? actor)?  $default,) {final _that = this;
switch (_that) {
case _AuditLogDto() when $default != null:
return $default(_that.id,_that.action,_that.resource,_that.resourceId,_that.metadata,_that.createdAt,_that.actor);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AuditLogDto extends AuditLogDto {
  const _AuditLogDto({required this.id, this.action = '', this.resource, this.resourceId, this.metadata, this.createdAt, this.actor}): super._();
  factory _AuditLogDto.fromJson(Map<String, dynamic> json) => _$AuditLogDtoFromJson(json);

@override final  String id;
@override@JsonKey() final  String action;
@override final  String? resource;
@override final  String? resourceId;
@override final  Object? metadata;
@override final  String? createdAt;
@override final  AuditActorDto? actor;

/// Create a copy of AuditLogDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AuditLogDtoCopyWith<_AuditLogDto> get copyWith => __$AuditLogDtoCopyWithImpl<_AuditLogDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AuditLogDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AuditLogDto&&(identical(other.id, id) || other.id == id)&&(identical(other.action, action) || other.action == action)&&(identical(other.resource, resource) || other.resource == resource)&&(identical(other.resourceId, resourceId) || other.resourceId == resourceId)&&const DeepCollectionEquality().equals(other.metadata, metadata)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.actor, actor) || other.actor == actor));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,action,resource,resourceId,const DeepCollectionEquality().hash(metadata),createdAt,actor);
}

@override
String toString() {
    return 'AuditLogDto(id: $id, action: $action, resource: $resource, resourceId: $resourceId, metadata: $metadata, createdAt: $createdAt, actor: $actor)';
}


}

/// @nodoc
abstract mixin class _$AuditLogDtoCopyWith<$Res> implements $AuditLogDtoCopyWith<$Res> {
  factory _$AuditLogDtoCopyWith(_AuditLogDto value, $Res Function(_AuditLogDto) _then) = __$AuditLogDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String action, String? resource, String? resourceId, Object? metadata, String? createdAt, AuditActorDto? actor
});


@override $AuditActorDtoCopyWith<$Res>? get actor;

}
/// @nodoc
class __$AuditLogDtoCopyWithImpl<$Res>
    implements _$AuditLogDtoCopyWith<$Res> {
  __$AuditLogDtoCopyWithImpl(this._self, this._then);

  final _AuditLogDto _self;
  final $Res Function(_AuditLogDto) _then;

/// Create a copy of AuditLogDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? action = null,Object? resource = freezed,Object? resourceId = freezed,Object? metadata = freezed,Object? createdAt = freezed,Object? actor = freezed,}) {
  return _then(_AuditLogDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,resource: freezed == resource ? _self.resource : resource // ignore: cast_nullable_to_non_nullable
as String?,resourceId: freezed == resourceId ? _self.resourceId : resourceId // ignore: cast_nullable_to_non_nullable
as String?,metadata: freezed == metadata ? _self.metadata : metadata ,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,actor: freezed == actor ? _self.actor : actor // ignore: cast_nullable_to_non_nullable
as AuditActorDto?,
  ));
}

/// Create a copy of AuditLogDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AuditActorDtoCopyWith<$Res>? get actor {
    if (_self.actor == null) {
    return null;
  }

  return $AuditActorDtoCopyWith<$Res>(_self.actor!, (value) {
    return _then(_self.copyWith(actor: value));
  });
}
}


/// @nodoc
mixin _$AuditActorDto {

 String get id; String? get displayName; String? get userName; String? get avatar;
/// Create a copy of AuditActorDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AuditActorDtoCopyWith<AuditActorDto> get copyWith => _$AuditActorDtoCopyWithImpl<AuditActorDto>(this as AuditActorDto, _$identity);

  /// Serializes this AuditActorDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as AuditActorDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuditActorDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.userName, _this.userName) || other.userName == _this.userName)&&(identical(other.avatar, _this.avatar) || other.avatar == _this.avatar));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as AuditActorDto;
  return Object.hash(runtimeType,_this.id,_this.displayName,_this.userName,_this.avatar);
}

@override
String toString() {
  final _this = this as AuditActorDto;
  return 'AuditActorDto(id: ${_this.id}, displayName: ${_this.displayName}, userName: ${_this.userName}, avatar: ${_this.avatar})';
}


}

/// @nodoc
abstract mixin class $AuditActorDtoCopyWith<$Res>  {
  factory $AuditActorDtoCopyWith(AuditActorDto value, $Res Function(AuditActorDto) _then) = _$AuditActorDtoCopyWithImpl;
@useResult
$Res call({
 String id, String? displayName, String? userName, String? avatar
});




}
/// @nodoc
class _$AuditActorDtoCopyWithImpl<$Res>
    implements $AuditActorDtoCopyWith<$Res> {
  _$AuditActorDtoCopyWithImpl(this._self, this._then);

  final AuditActorDto _self;
  final $Res Function(AuditActorDto) _then;

/// Create a copy of AuditActorDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? displayName = freezed,Object? userName = freezed,Object? avatar = freezed,}) {
  return _then(AuditActorDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: freezed == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String?,userName: freezed == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String?,avatar: freezed == avatar ? _self.avatar : avatar // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [AuditActorDto].
extension AuditActorDtoPatterns on AuditActorDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AuditActorDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AuditActorDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AuditActorDto value)  $default,){
final _that = this;
switch (_that) {
case _AuditActorDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AuditActorDto value)?  $default,){
final _that = this;
switch (_that) {
case _AuditActorDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String? displayName,  String? userName,  String? avatar)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AuditActorDto() when $default != null:
return $default(_that.id,_that.displayName,_that.userName,_that.avatar);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String? displayName,  String? userName,  String? avatar)  $default,) {final _that = this;
switch (_that) {
case _AuditActorDto():
return $default(_that.id,_that.displayName,_that.userName,_that.avatar);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String? displayName,  String? userName,  String? avatar)?  $default,) {final _that = this;
switch (_that) {
case _AuditActorDto() when $default != null:
return $default(_that.id,_that.displayName,_that.userName,_that.avatar);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AuditActorDto extends AuditActorDto {
  const _AuditActorDto({required this.id, this.displayName, this.userName, this.avatar}): super._();
  factory _AuditActorDto.fromJson(Map<String, dynamic> json) => _$AuditActorDtoFromJson(json);

@override final  String id;
@override final  String? displayName;
@override final  String? userName;
@override final  String? avatar;

/// Create a copy of AuditActorDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AuditActorDtoCopyWith<_AuditActorDto> get copyWith => __$AuditActorDtoCopyWithImpl<_AuditActorDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AuditActorDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AuditActorDto&&(identical(other.id, id) || other.id == id)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.userName, userName) || other.userName == userName)&&(identical(other.avatar, avatar) || other.avatar == avatar));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,displayName,userName,avatar);
}

@override
String toString() {
    return 'AuditActorDto(id: $id, displayName: $displayName, userName: $userName, avatar: $avatar)';
}


}

/// @nodoc
abstract mixin class _$AuditActorDtoCopyWith<$Res> implements $AuditActorDtoCopyWith<$Res> {
  factory _$AuditActorDtoCopyWith(_AuditActorDto value, $Res Function(_AuditActorDto) _then) = __$AuditActorDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String? displayName, String? userName, String? avatar
});




}
/// @nodoc
class __$AuditActorDtoCopyWithImpl<$Res>
    implements _$AuditActorDtoCopyWith<$Res> {
  __$AuditActorDtoCopyWithImpl(this._self, this._then);

  final _AuditActorDto _self;
  final $Res Function(_AuditActorDto) _then;

/// Create a copy of AuditActorDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? displayName = freezed,Object? userName = freezed,Object? avatar = freezed,}) {
  return _then(_AuditActorDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: freezed == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String?,userName: freezed == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String?,avatar: freezed == avatar ? _self.avatar : avatar // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
