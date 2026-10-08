// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'admin_entities.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AdminStats {

 int get totalUsers; int get totalCommunities; int get totalPosts; int get totalBusinesses; int get totalEvents; int get totalJobs; int get totalStudents; int get pendingPosts; int get pendingCommunityApproval; int get pendingBusinessVerification; int get pendingJobApproval; int get pendingEventApproval; int get pendingStudentVerification; int get activeToday; int get activeWeek; int get activeMonth; List<ActivityItem> get recentActivity; List<NewMember> get newestUsers;
/// Create a copy of AdminStats
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminStatsCopyWith<AdminStats> get copyWith => _$AdminStatsCopyWithImpl<AdminStats>(this as AdminStats, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminStats;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminStats&&(identical(other.totalUsers, _this.totalUsers) || other.totalUsers == _this.totalUsers)&&(identical(other.totalCommunities, _this.totalCommunities) || other.totalCommunities == _this.totalCommunities)&&(identical(other.totalPosts, _this.totalPosts) || other.totalPosts == _this.totalPosts)&&(identical(other.totalBusinesses, _this.totalBusinesses) || other.totalBusinesses == _this.totalBusinesses)&&(identical(other.totalEvents, _this.totalEvents) || other.totalEvents == _this.totalEvents)&&(identical(other.totalJobs, _this.totalJobs) || other.totalJobs == _this.totalJobs)&&(identical(other.totalStudents, _this.totalStudents) || other.totalStudents == _this.totalStudents)&&(identical(other.pendingPosts, _this.pendingPosts) || other.pendingPosts == _this.pendingPosts)&&(identical(other.pendingCommunityApproval, _this.pendingCommunityApproval) || other.pendingCommunityApproval == _this.pendingCommunityApproval)&&(identical(other.pendingBusinessVerification, _this.pendingBusinessVerification) || other.pendingBusinessVerification == _this.pendingBusinessVerification)&&(identical(other.pendingJobApproval, _this.pendingJobApproval) || other.pendingJobApproval == _this.pendingJobApproval)&&(identical(other.pendingEventApproval, _this.pendingEventApproval) || other.pendingEventApproval == _this.pendingEventApproval)&&(identical(other.pendingStudentVerification, _this.pendingStudentVerification) || other.pendingStudentVerification == _this.pendingStudentVerification)&&(identical(other.activeToday, _this.activeToday) || other.activeToday == _this.activeToday)&&(identical(other.activeWeek, _this.activeWeek) || other.activeWeek == _this.activeWeek)&&(identical(other.activeMonth, _this.activeMonth) || other.activeMonth == _this.activeMonth)&&const DeepCollectionEquality().equals(other.recentActivity, _this.recentActivity)&&const DeepCollectionEquality().equals(other.newestUsers, _this.newestUsers));
}


@override
int get hashCode {
  final _this = this as AdminStats;
  return Object.hash(runtimeType,_this.totalUsers,_this.totalCommunities,_this.totalPosts,_this.totalBusinesses,_this.totalEvents,_this.totalJobs,_this.totalStudents,_this.pendingPosts,_this.pendingCommunityApproval,_this.pendingBusinessVerification,_this.pendingJobApproval,_this.pendingEventApproval,_this.pendingStudentVerification,_this.activeToday,_this.activeWeek,_this.activeMonth,const DeepCollectionEquality().hash(_this.recentActivity),const DeepCollectionEquality().hash(_this.newestUsers));
}

@override
String toString() {
  final _this = this as AdminStats;
  return 'AdminStats(totalUsers: ${_this.totalUsers}, totalCommunities: ${_this.totalCommunities}, totalPosts: ${_this.totalPosts}, totalBusinesses: ${_this.totalBusinesses}, totalEvents: ${_this.totalEvents}, totalJobs: ${_this.totalJobs}, totalStudents: ${_this.totalStudents}, pendingPosts: ${_this.pendingPosts}, pendingCommunityApproval: ${_this.pendingCommunityApproval}, pendingBusinessVerification: ${_this.pendingBusinessVerification}, pendingJobApproval: ${_this.pendingJobApproval}, pendingEventApproval: ${_this.pendingEventApproval}, pendingStudentVerification: ${_this.pendingStudentVerification}, activeToday: ${_this.activeToday}, activeWeek: ${_this.activeWeek}, activeMonth: ${_this.activeMonth}, recentActivity: ${_this.recentActivity}, newestUsers: ${_this.newestUsers})';
}


}

/// @nodoc
abstract mixin class $AdminStatsCopyWith<$Res>  {
  factory $AdminStatsCopyWith(AdminStats value, $Res Function(AdminStats) _then) = _$AdminStatsCopyWithImpl;
@useResult
$Res call({
 int totalUsers, int totalCommunities, int totalPosts, int totalBusinesses, int totalEvents, int totalJobs, int totalStudents, int pendingPosts, int pendingCommunityApproval, int pendingBusinessVerification, int pendingJobApproval, int pendingEventApproval, int pendingStudentVerification, int activeToday, int activeWeek, int activeMonth, List<ActivityItem> recentActivity, List<NewMember> newestUsers
});




}
/// @nodoc
class _$AdminStatsCopyWithImpl<$Res>
    implements $AdminStatsCopyWith<$Res> {
  _$AdminStatsCopyWithImpl(this._self, this._then);

  final AdminStats _self;
  final $Res Function(AdminStats) _then;

/// Create a copy of AdminStats
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? totalUsers = null,Object? totalCommunities = null,Object? totalPosts = null,Object? totalBusinesses = null,Object? totalEvents = null,Object? totalJobs = null,Object? totalStudents = null,Object? pendingPosts = null,Object? pendingCommunityApproval = null,Object? pendingBusinessVerification = null,Object? pendingJobApproval = null,Object? pendingEventApproval = null,Object? pendingStudentVerification = null,Object? activeToday = null,Object? activeWeek = null,Object? activeMonth = null,Object? recentActivity = null,Object? newestUsers = null,}) {
  return _then(AdminStats(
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
as List<ActivityItem>,newestUsers: null == newestUsers ? _self.newestUsers : newestUsers // ignore: cast_nullable_to_non_nullable
as List<NewMember>,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminStats].
extension AdminStatsPatterns on AdminStats {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminStats value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminStats() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminStats value)  $default,){
final _that = this;
switch (_that) {
case _AdminStats():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminStats value)?  $default,){
final _that = this;
switch (_that) {
case _AdminStats() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int totalUsers,  int totalCommunities,  int totalPosts,  int totalBusinesses,  int totalEvents,  int totalJobs,  int totalStudents,  int pendingPosts,  int pendingCommunityApproval,  int pendingBusinessVerification,  int pendingJobApproval,  int pendingEventApproval,  int pendingStudentVerification,  int activeToday,  int activeWeek,  int activeMonth,  List<ActivityItem> recentActivity,  List<NewMember> newestUsers)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminStats() when $default != null:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int totalUsers,  int totalCommunities,  int totalPosts,  int totalBusinesses,  int totalEvents,  int totalJobs,  int totalStudents,  int pendingPosts,  int pendingCommunityApproval,  int pendingBusinessVerification,  int pendingJobApproval,  int pendingEventApproval,  int pendingStudentVerification,  int activeToday,  int activeWeek,  int activeMonth,  List<ActivityItem> recentActivity,  List<NewMember> newestUsers)  $default,) {final _that = this;
switch (_that) {
case _AdminStats():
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int totalUsers,  int totalCommunities,  int totalPosts,  int totalBusinesses,  int totalEvents,  int totalJobs,  int totalStudents,  int pendingPosts,  int pendingCommunityApproval,  int pendingBusinessVerification,  int pendingJobApproval,  int pendingEventApproval,  int pendingStudentVerification,  int activeToday,  int activeWeek,  int activeMonth,  List<ActivityItem> recentActivity,  List<NewMember> newestUsers)?  $default,) {final _that = this;
switch (_that) {
case _AdminStats() when $default != null:
return $default(_that.totalUsers,_that.totalCommunities,_that.totalPosts,_that.totalBusinesses,_that.totalEvents,_that.totalJobs,_that.totalStudents,_that.pendingPosts,_that.pendingCommunityApproval,_that.pendingBusinessVerification,_that.pendingJobApproval,_that.pendingEventApproval,_that.pendingStudentVerification,_that.activeToday,_that.activeWeek,_that.activeMonth,_that.recentActivity,_that.newestUsers);case _:
  return null;

}
}

}

/// @nodoc


class _AdminStats extends AdminStats {
  const _AdminStats({this.totalUsers = 0, this.totalCommunities = 0, this.totalPosts = 0, this.totalBusinesses = 0, this.totalEvents = 0, this.totalJobs = 0, this.totalStudents = 0, this.pendingPosts = 0, this.pendingCommunityApproval = 0, this.pendingBusinessVerification = 0, this.pendingJobApproval = 0, this.pendingEventApproval = 0, this.pendingStudentVerification = 0, this.activeToday = 0, this.activeWeek = 0, this.activeMonth = 0,  List<ActivityItem> recentActivity = const [],  List<NewMember> newestUsers = const []}): _recentActivity = recentActivity,_newestUsers = newestUsers,super._();
  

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
 final  List<ActivityItem> _recentActivity;
@override@JsonKey() List<ActivityItem> get recentActivity {
  if (_recentActivity is EqualUnmodifiableListView) return _recentActivity;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_recentActivity);
}

 final  List<NewMember> _newestUsers;
@override@JsonKey() List<NewMember> get newestUsers {
  if (_newestUsers is EqualUnmodifiableListView) return _newestUsers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_newestUsers);
}


/// Create a copy of AdminStats
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminStatsCopyWith<_AdminStats> get copyWith => __$AdminStatsCopyWithImpl<_AdminStats>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminStats&&(identical(other.totalUsers, totalUsers) || other.totalUsers == totalUsers)&&(identical(other.totalCommunities, totalCommunities) || other.totalCommunities == totalCommunities)&&(identical(other.totalPosts, totalPosts) || other.totalPosts == totalPosts)&&(identical(other.totalBusinesses, totalBusinesses) || other.totalBusinesses == totalBusinesses)&&(identical(other.totalEvents, totalEvents) || other.totalEvents == totalEvents)&&(identical(other.totalJobs, totalJobs) || other.totalJobs == totalJobs)&&(identical(other.totalStudents, totalStudents) || other.totalStudents == totalStudents)&&(identical(other.pendingPosts, pendingPosts) || other.pendingPosts == pendingPosts)&&(identical(other.pendingCommunityApproval, pendingCommunityApproval) || other.pendingCommunityApproval == pendingCommunityApproval)&&(identical(other.pendingBusinessVerification, pendingBusinessVerification) || other.pendingBusinessVerification == pendingBusinessVerification)&&(identical(other.pendingJobApproval, pendingJobApproval) || other.pendingJobApproval == pendingJobApproval)&&(identical(other.pendingEventApproval, pendingEventApproval) || other.pendingEventApproval == pendingEventApproval)&&(identical(other.pendingStudentVerification, pendingStudentVerification) || other.pendingStudentVerification == pendingStudentVerification)&&(identical(other.activeToday, activeToday) || other.activeToday == activeToday)&&(identical(other.activeWeek, activeWeek) || other.activeWeek == activeWeek)&&(identical(other.activeMonth, activeMonth) || other.activeMonth == activeMonth)&&const DeepCollectionEquality().equals(other.recentActivity, _recentActivity)&&const DeepCollectionEquality().equals(other.newestUsers, _newestUsers));
}


@override
int get hashCode {
    return Object.hash(runtimeType,totalUsers,totalCommunities,totalPosts,totalBusinesses,totalEvents,totalJobs,totalStudents,pendingPosts,pendingCommunityApproval,pendingBusinessVerification,pendingJobApproval,pendingEventApproval,pendingStudentVerification,activeToday,activeWeek,activeMonth,const DeepCollectionEquality().hash(_recentActivity),const DeepCollectionEquality().hash(_newestUsers));
}

@override
String toString() {
    return 'AdminStats(totalUsers: $totalUsers, totalCommunities: $totalCommunities, totalPosts: $totalPosts, totalBusinesses: $totalBusinesses, totalEvents: $totalEvents, totalJobs: $totalJobs, totalStudents: $totalStudents, pendingPosts: $pendingPosts, pendingCommunityApproval: $pendingCommunityApproval, pendingBusinessVerification: $pendingBusinessVerification, pendingJobApproval: $pendingJobApproval, pendingEventApproval: $pendingEventApproval, pendingStudentVerification: $pendingStudentVerification, activeToday: $activeToday, activeWeek: $activeWeek, activeMonth: $activeMonth, recentActivity: $recentActivity, newestUsers: $newestUsers)';
}


}

/// @nodoc
abstract mixin class _$AdminStatsCopyWith<$Res> implements $AdminStatsCopyWith<$Res> {
  factory _$AdminStatsCopyWith(_AdminStats value, $Res Function(_AdminStats) _then) = __$AdminStatsCopyWithImpl;
@override @useResult
$Res call({
 int totalUsers, int totalCommunities, int totalPosts, int totalBusinesses, int totalEvents, int totalJobs, int totalStudents, int pendingPosts, int pendingCommunityApproval, int pendingBusinessVerification, int pendingJobApproval, int pendingEventApproval, int pendingStudentVerification, int activeToday, int activeWeek, int activeMonth, List<ActivityItem> recentActivity, List<NewMember> newestUsers
});




}
/// @nodoc
class __$AdminStatsCopyWithImpl<$Res>
    implements _$AdminStatsCopyWith<$Res> {
  __$AdminStatsCopyWithImpl(this._self, this._then);

  final _AdminStats _self;
  final $Res Function(_AdminStats) _then;

/// Create a copy of AdminStats
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? totalUsers = null,Object? totalCommunities = null,Object? totalPosts = null,Object? totalBusinesses = null,Object? totalEvents = null,Object? totalJobs = null,Object? totalStudents = null,Object? pendingPosts = null,Object? pendingCommunityApproval = null,Object? pendingBusinessVerification = null,Object? pendingJobApproval = null,Object? pendingEventApproval = null,Object? pendingStudentVerification = null,Object? activeToday = null,Object? activeWeek = null,Object? activeMonth = null,Object? recentActivity = null,Object? newestUsers = null,}) {
  return _then(_AdminStats(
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
as List<ActivityItem>,newestUsers: null == newestUsers ? _self._newestUsers : newestUsers // ignore: cast_nullable_to_non_nullable
as List<NewMember>,
  ));
}


}

/// @nodoc
mixin _$ActivityItem {

 String get type; String get message; String? get userName; DateTime? get createdAt;
/// Create a copy of ActivityItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ActivityItemCopyWith<ActivityItem> get copyWith => _$ActivityItemCopyWithImpl<ActivityItem>(this as ActivityItem, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ActivityItem;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ActivityItem&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.message, _this.message) || other.message == _this.message)&&(identical(other.userName, _this.userName) || other.userName == _this.userName)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as ActivityItem;
  return Object.hash(runtimeType,_this.type,_this.message,_this.userName,_this.createdAt);
}

@override
String toString() {
  final _this = this as ActivityItem;
  return 'ActivityItem(type: ${_this.type}, message: ${_this.message}, userName: ${_this.userName}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $ActivityItemCopyWith<$Res>  {
  factory $ActivityItemCopyWith(ActivityItem value, $Res Function(ActivityItem) _then) = _$ActivityItemCopyWithImpl;
@useResult
$Res call({
 String type, String message, String? userName, DateTime? createdAt
});




}
/// @nodoc
class _$ActivityItemCopyWithImpl<$Res>
    implements $ActivityItemCopyWith<$Res> {
  _$ActivityItemCopyWithImpl(this._self, this._then);

  final ActivityItem _self;
  final $Res Function(ActivityItem) _then;

/// Create a copy of ActivityItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? type = null,Object? message = null,Object? userName = freezed,Object? createdAt = freezed,}) {
  return _then(ActivityItem(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,userName: freezed == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [ActivityItem].
extension ActivityItemPatterns on ActivityItem {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ActivityItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ActivityItem() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ActivityItem value)  $default,){
final _that = this;
switch (_that) {
case _ActivityItem():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ActivityItem value)?  $default,){
final _that = this;
switch (_that) {
case _ActivityItem() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String type,  String message,  String? userName,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ActivityItem() when $default != null:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String type,  String message,  String? userName,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _ActivityItem():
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String type,  String message,  String? userName,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _ActivityItem() when $default != null:
return $default(_that.type,_that.message,_that.userName,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _ActivityItem implements ActivityItem {
  const _ActivityItem({required this.type, required this.message, this.userName, this.createdAt});
  

@override final  String type;
@override final  String message;
@override final  String? userName;
@override final  DateTime? createdAt;

/// Create a copy of ActivityItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ActivityItemCopyWith<_ActivityItem> get copyWith => __$ActivityItemCopyWithImpl<_ActivityItem>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ActivityItem&&(identical(other.type, type) || other.type == type)&&(identical(other.message, message) || other.message == message)&&(identical(other.userName, userName) || other.userName == userName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,type,message,userName,createdAt);
}

@override
String toString() {
    return 'ActivityItem(type: $type, message: $message, userName: $userName, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$ActivityItemCopyWith<$Res> implements $ActivityItemCopyWith<$Res> {
  factory _$ActivityItemCopyWith(_ActivityItem value, $Res Function(_ActivityItem) _then) = __$ActivityItemCopyWithImpl;
@override @useResult
$Res call({
 String type, String message, String? userName, DateTime? createdAt
});




}
/// @nodoc
class __$ActivityItemCopyWithImpl<$Res>
    implements _$ActivityItemCopyWith<$Res> {
  __$ActivityItemCopyWithImpl(this._self, this._then);

  final _ActivityItem _self;
  final $Res Function(_ActivityItem) _then;

/// Create a copy of ActivityItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? type = null,Object? message = null,Object? userName = freezed,Object? createdAt = freezed,}) {
  return _then(_ActivityItem(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,userName: freezed == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$NewMember {

 String get id; String get displayName; String get userName; DateTime? get createdAt;
/// Create a copy of NewMember
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NewMemberCopyWith<NewMember> get copyWith => _$NewMemberCopyWithImpl<NewMember>(this as NewMember, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as NewMember;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NewMember&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.userName, _this.userName) || other.userName == _this.userName)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as NewMember;
  return Object.hash(runtimeType,_this.id,_this.displayName,_this.userName,_this.createdAt);
}

@override
String toString() {
  final _this = this as NewMember;
  return 'NewMember(id: ${_this.id}, displayName: ${_this.displayName}, userName: ${_this.userName}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $NewMemberCopyWith<$Res>  {
  factory $NewMemberCopyWith(NewMember value, $Res Function(NewMember) _then) = _$NewMemberCopyWithImpl;
@useResult
$Res call({
 String id, String displayName, String userName, DateTime? createdAt
});




}
/// @nodoc
class _$NewMemberCopyWithImpl<$Res>
    implements $NewMemberCopyWith<$Res> {
  _$NewMemberCopyWithImpl(this._self, this._then);

  final NewMember _self;
  final $Res Function(NewMember) _then;

/// Create a copy of NewMember
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? displayName = null,Object? userName = null,Object? createdAt = freezed,}) {
  return _then(NewMember(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,userName: null == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [NewMember].
extension NewMemberPatterns on NewMember {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NewMember value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NewMember() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NewMember value)  $default,){
final _that = this;
switch (_that) {
case _NewMember():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NewMember value)?  $default,){
final _that = this;
switch (_that) {
case _NewMember() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String displayName,  String userName,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NewMember() when $default != null:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String displayName,  String userName,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _NewMember():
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String displayName,  String userName,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _NewMember() when $default != null:
return $default(_that.id,_that.displayName,_that.userName,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _NewMember extends NewMember {
  const _NewMember({required this.id, required this.displayName, required this.userName, this.createdAt}): super._();
  

@override final  String id;
@override final  String displayName;
@override final  String userName;
@override final  DateTime? createdAt;

/// Create a copy of NewMember
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NewMemberCopyWith<_NewMember> get copyWith => __$NewMemberCopyWithImpl<_NewMember>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _NewMember&&(identical(other.id, id) || other.id == id)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.userName, userName) || other.userName == userName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,displayName,userName,createdAt);
}

@override
String toString() {
    return 'NewMember(id: $id, displayName: $displayName, userName: $userName, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$NewMemberCopyWith<$Res> implements $NewMemberCopyWith<$Res> {
  factory _$NewMemberCopyWith(_NewMember value, $Res Function(_NewMember) _then) = __$NewMemberCopyWithImpl;
@override @useResult
$Res call({
 String id, String displayName, String userName, DateTime? createdAt
});




}
/// @nodoc
class __$NewMemberCopyWithImpl<$Res>
    implements _$NewMemberCopyWith<$Res> {
  __$NewMemberCopyWithImpl(this._self, this._then);

  final _NewMember _self;
  final $Res Function(_NewMember) _then;

/// Create a copy of NewMember
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? displayName = null,Object? userName = null,Object? createdAt = freezed,}) {
  return _then(_NewMember(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,userName: null == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$GrowthChart {

 List<DateTime> get labels; List<int> get users; List<int> get communities; List<int> get posts; int get eventsUpcoming; int get eventsPast30d; int get businessActive; int get businessTotal; int get jobActive; int get jobTotal;
/// Create a copy of GrowthChart
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GrowthChartCopyWith<GrowthChart> get copyWith => _$GrowthChartCopyWithImpl<GrowthChart>(this as GrowthChart, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as GrowthChart;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GrowthChart&&const DeepCollectionEquality().equals(other.labels, _this.labels)&&const DeepCollectionEquality().equals(other.users, _this.users)&&const DeepCollectionEquality().equals(other.communities, _this.communities)&&const DeepCollectionEquality().equals(other.posts, _this.posts)&&(identical(other.eventsUpcoming, _this.eventsUpcoming) || other.eventsUpcoming == _this.eventsUpcoming)&&(identical(other.eventsPast30d, _this.eventsPast30d) || other.eventsPast30d == _this.eventsPast30d)&&(identical(other.businessActive, _this.businessActive) || other.businessActive == _this.businessActive)&&(identical(other.businessTotal, _this.businessTotal) || other.businessTotal == _this.businessTotal)&&(identical(other.jobActive, _this.jobActive) || other.jobActive == _this.jobActive)&&(identical(other.jobTotal, _this.jobTotal) || other.jobTotal == _this.jobTotal));
}


@override
int get hashCode {
  final _this = this as GrowthChart;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.labels),const DeepCollectionEquality().hash(_this.users),const DeepCollectionEquality().hash(_this.communities),const DeepCollectionEquality().hash(_this.posts),_this.eventsUpcoming,_this.eventsPast30d,_this.businessActive,_this.businessTotal,_this.jobActive,_this.jobTotal);
}

@override
String toString() {
  final _this = this as GrowthChart;
  return 'GrowthChart(labels: ${_this.labels}, users: ${_this.users}, communities: ${_this.communities}, posts: ${_this.posts}, eventsUpcoming: ${_this.eventsUpcoming}, eventsPast30d: ${_this.eventsPast30d}, businessActive: ${_this.businessActive}, businessTotal: ${_this.businessTotal}, jobActive: ${_this.jobActive}, jobTotal: ${_this.jobTotal})';
}


}

/// @nodoc
abstract mixin class $GrowthChartCopyWith<$Res>  {
  factory $GrowthChartCopyWith(GrowthChart value, $Res Function(GrowthChart) _then) = _$GrowthChartCopyWithImpl;
@useResult
$Res call({
 List<DateTime> labels, List<int> users, List<int> communities, List<int> posts, int eventsUpcoming, int eventsPast30d, int businessActive, int businessTotal, int jobActive, int jobTotal
});




}
/// @nodoc
class _$GrowthChartCopyWithImpl<$Res>
    implements $GrowthChartCopyWith<$Res> {
  _$GrowthChartCopyWithImpl(this._self, this._then);

  final GrowthChart _self;
  final $Res Function(GrowthChart) _then;

/// Create a copy of GrowthChart
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? labels = null,Object? users = null,Object? communities = null,Object? posts = null,Object? eventsUpcoming = null,Object? eventsPast30d = null,Object? businessActive = null,Object? businessTotal = null,Object? jobActive = null,Object? jobTotal = null,}) {
  return _then(GrowthChart(
labels: null == labels ? _self.labels : labels // ignore: cast_nullable_to_non_nullable
as List<DateTime>,users: null == users ? _self.users : users // ignore: cast_nullable_to_non_nullable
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


/// Adds pattern-matching-related methods to [GrowthChart].
extension GrowthChartPatterns on GrowthChart {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GrowthChart value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GrowthChart() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GrowthChart value)  $default,){
final _that = this;
switch (_that) {
case _GrowthChart():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GrowthChart value)?  $default,){
final _that = this;
switch (_that) {
case _GrowthChart() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<DateTime> labels,  List<int> users,  List<int> communities,  List<int> posts,  int eventsUpcoming,  int eventsPast30d,  int businessActive,  int businessTotal,  int jobActive,  int jobTotal)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GrowthChart() when $default != null:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<DateTime> labels,  List<int> users,  List<int> communities,  List<int> posts,  int eventsUpcoming,  int eventsPast30d,  int businessActive,  int businessTotal,  int jobActive,  int jobTotal)  $default,) {final _that = this;
switch (_that) {
case _GrowthChart():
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<DateTime> labels,  List<int> users,  List<int> communities,  List<int> posts,  int eventsUpcoming,  int eventsPast30d,  int businessActive,  int businessTotal,  int jobActive,  int jobTotal)?  $default,) {final _that = this;
switch (_that) {
case _GrowthChart() when $default != null:
return $default(_that.labels,_that.users,_that.communities,_that.posts,_that.eventsUpcoming,_that.eventsPast30d,_that.businessActive,_that.businessTotal,_that.jobActive,_that.jobTotal);case _:
  return null;

}
}

}

/// @nodoc


class _GrowthChart implements GrowthChart {
  const _GrowthChart({ List<DateTime> labels = const [],  List<int> users = const [],  List<int> communities = const [],  List<int> posts = const [], this.eventsUpcoming = 0, this.eventsPast30d = 0, this.businessActive = 0, this.businessTotal = 0, this.jobActive = 0, this.jobTotal = 0}): _labels = labels,_users = users,_communities = communities,_posts = posts;
  

 final  List<DateTime> _labels;
@override@JsonKey() List<DateTime> get labels {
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

/// Create a copy of GrowthChart
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GrowthChartCopyWith<_GrowthChart> get copyWith => __$GrowthChartCopyWithImpl<_GrowthChart>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GrowthChart&&const DeepCollectionEquality().equals(other.labels, _labels)&&const DeepCollectionEquality().equals(other.users, _users)&&const DeepCollectionEquality().equals(other.communities, _communities)&&const DeepCollectionEquality().equals(other.posts, _posts)&&(identical(other.eventsUpcoming, eventsUpcoming) || other.eventsUpcoming == eventsUpcoming)&&(identical(other.eventsPast30d, eventsPast30d) || other.eventsPast30d == eventsPast30d)&&(identical(other.businessActive, businessActive) || other.businessActive == businessActive)&&(identical(other.businessTotal, businessTotal) || other.businessTotal == businessTotal)&&(identical(other.jobActive, jobActive) || other.jobActive == jobActive)&&(identical(other.jobTotal, jobTotal) || other.jobTotal == jobTotal));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_labels),const DeepCollectionEquality().hash(_users),const DeepCollectionEquality().hash(_communities),const DeepCollectionEquality().hash(_posts),eventsUpcoming,eventsPast30d,businessActive,businessTotal,jobActive,jobTotal);
}

@override
String toString() {
    return 'GrowthChart(labels: $labels, users: $users, communities: $communities, posts: $posts, eventsUpcoming: $eventsUpcoming, eventsPast30d: $eventsPast30d, businessActive: $businessActive, businessTotal: $businessTotal, jobActive: $jobActive, jobTotal: $jobTotal)';
}


}

/// @nodoc
abstract mixin class _$GrowthChartCopyWith<$Res> implements $GrowthChartCopyWith<$Res> {
  factory _$GrowthChartCopyWith(_GrowthChart value, $Res Function(_GrowthChart) _then) = __$GrowthChartCopyWithImpl;
@override @useResult
$Res call({
 List<DateTime> labels, List<int> users, List<int> communities, List<int> posts, int eventsUpcoming, int eventsPast30d, int businessActive, int businessTotal, int jobActive, int jobTotal
});




}
/// @nodoc
class __$GrowthChartCopyWithImpl<$Res>
    implements _$GrowthChartCopyWith<$Res> {
  __$GrowthChartCopyWithImpl(this._self, this._then);

  final _GrowthChart _self;
  final $Res Function(_GrowthChart) _then;

/// Create a copy of GrowthChart
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? labels = null,Object? users = null,Object? communities = null,Object? posts = null,Object? eventsUpcoming = null,Object? eventsPast30d = null,Object? businessActive = null,Object? businessTotal = null,Object? jobActive = null,Object? jobTotal = null,}) {
  return _then(_GrowthChart(
labels: null == labels ? _self._labels : labels // ignore: cast_nullable_to_non_nullable
as List<DateTime>,users: null == users ? _self._users : users // ignore: cast_nullable_to_non_nullable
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
mixin _$CommunityAnalytics {

 int get total; int get totalMembers;
/// Create a copy of CommunityAnalytics
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityAnalyticsCopyWith<CommunityAnalytics> get copyWith => _$CommunityAnalyticsCopyWithImpl<CommunityAnalytics>(this as CommunityAnalytics, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as CommunityAnalytics;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityAnalytics&&(identical(other.total, _this.total) || other.total == _this.total)&&(identical(other.totalMembers, _this.totalMembers) || other.totalMembers == _this.totalMembers));
}


@override
int get hashCode {
  final _this = this as CommunityAnalytics;
  return Object.hash(runtimeType,_this.total,_this.totalMembers);
}

@override
String toString() {
  final _this = this as CommunityAnalytics;
  return 'CommunityAnalytics(total: ${_this.total}, totalMembers: ${_this.totalMembers})';
}


}

/// @nodoc
abstract mixin class $CommunityAnalyticsCopyWith<$Res>  {
  factory $CommunityAnalyticsCopyWith(CommunityAnalytics value, $Res Function(CommunityAnalytics) _then) = _$CommunityAnalyticsCopyWithImpl;
@useResult
$Res call({
 int total, int totalMembers
});




}
/// @nodoc
class _$CommunityAnalyticsCopyWithImpl<$Res>
    implements $CommunityAnalyticsCopyWith<$Res> {
  _$CommunityAnalyticsCopyWithImpl(this._self, this._then);

  final CommunityAnalytics _self;
  final $Res Function(CommunityAnalytics) _then;

/// Create a copy of CommunityAnalytics
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? total = null,Object? totalMembers = null,}) {
  return _then(CommunityAnalytics(
total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,totalMembers: null == totalMembers ? _self.totalMembers : totalMembers // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [CommunityAnalytics].
extension CommunityAnalyticsPatterns on CommunityAnalytics {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityAnalytics value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityAnalytics() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityAnalytics value)  $default,){
final _that = this;
switch (_that) {
case _CommunityAnalytics():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityAnalytics value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityAnalytics() when $default != null:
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
case _CommunityAnalytics() when $default != null:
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
case _CommunityAnalytics():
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
case _CommunityAnalytics() when $default != null:
return $default(_that.total,_that.totalMembers);case _:
  return null;

}
}

}

/// @nodoc


class _CommunityAnalytics implements CommunityAnalytics {
  const _CommunityAnalytics({this.total = 0, this.totalMembers = 0});
  

@override@JsonKey() final  int total;
@override@JsonKey() final  int totalMembers;

/// Create a copy of CommunityAnalytics
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityAnalyticsCopyWith<_CommunityAnalytics> get copyWith => __$CommunityAnalyticsCopyWithImpl<_CommunityAnalytics>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityAnalytics&&(identical(other.total, total) || other.total == total)&&(identical(other.totalMembers, totalMembers) || other.totalMembers == totalMembers));
}


@override
int get hashCode {
    return Object.hash(runtimeType,total,totalMembers);
}

@override
String toString() {
    return 'CommunityAnalytics(total: $total, totalMembers: $totalMembers)';
}


}

/// @nodoc
abstract mixin class _$CommunityAnalyticsCopyWith<$Res> implements $CommunityAnalyticsCopyWith<$Res> {
  factory _$CommunityAnalyticsCopyWith(_CommunityAnalytics value, $Res Function(_CommunityAnalytics) _then) = __$CommunityAnalyticsCopyWithImpl;
@override @useResult
$Res call({
 int total, int totalMembers
});




}
/// @nodoc
class __$CommunityAnalyticsCopyWithImpl<$Res>
    implements _$CommunityAnalyticsCopyWith<$Res> {
  __$CommunityAnalyticsCopyWithImpl(this._self, this._then);

  final _CommunityAnalytics _self;
  final $Res Function(_CommunityAnalytics) _then;

/// Create a copy of CommunityAnalytics
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? total = null,Object? totalMembers = null,}) {
  return _then(_CommunityAnalytics(
total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,totalMembers: null == totalMembers ? _self.totalMembers : totalMembers // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$AuditActor {

 String get id; String get displayName; String get userName; String? get avatar;
/// Create a copy of AuditActor
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AuditActorCopyWith<AuditActor> get copyWith => _$AuditActorCopyWithImpl<AuditActor>(this as AuditActor, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AuditActor;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuditActor&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.userName, _this.userName) || other.userName == _this.userName)&&(identical(other.avatar, _this.avatar) || other.avatar == _this.avatar));
}


@override
int get hashCode {
  final _this = this as AuditActor;
  return Object.hash(runtimeType,_this.id,_this.displayName,_this.userName,_this.avatar);
}

@override
String toString() {
  final _this = this as AuditActor;
  return 'AuditActor(id: ${_this.id}, displayName: ${_this.displayName}, userName: ${_this.userName}, avatar: ${_this.avatar})';
}


}

/// @nodoc
abstract mixin class $AuditActorCopyWith<$Res>  {
  factory $AuditActorCopyWith(AuditActor value, $Res Function(AuditActor) _then) = _$AuditActorCopyWithImpl;
@useResult
$Res call({
 String id, String displayName, String userName, String? avatar
});




}
/// @nodoc
class _$AuditActorCopyWithImpl<$Res>
    implements $AuditActorCopyWith<$Res> {
  _$AuditActorCopyWithImpl(this._self, this._then);

  final AuditActor _self;
  final $Res Function(AuditActor) _then;

/// Create a copy of AuditActor
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? displayName = null,Object? userName = null,Object? avatar = freezed,}) {
  return _then(AuditActor(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,userName: null == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String,avatar: freezed == avatar ? _self.avatar : avatar // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [AuditActor].
extension AuditActorPatterns on AuditActor {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AuditActor value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AuditActor() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AuditActor value)  $default,){
final _that = this;
switch (_that) {
case _AuditActor():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AuditActor value)?  $default,){
final _that = this;
switch (_that) {
case _AuditActor() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String displayName,  String userName,  String? avatar)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AuditActor() when $default != null:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String displayName,  String userName,  String? avatar)  $default,) {final _that = this;
switch (_that) {
case _AuditActor():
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String displayName,  String userName,  String? avatar)?  $default,) {final _that = this;
switch (_that) {
case _AuditActor() when $default != null:
return $default(_that.id,_that.displayName,_that.userName,_that.avatar);case _:
  return null;

}
}

}

/// @nodoc


class _AuditActor extends AuditActor {
  const _AuditActor({required this.id, this.displayName = '', this.userName = '', this.avatar}): super._();
  

@override final  String id;
@override@JsonKey() final  String displayName;
@override@JsonKey() final  String userName;
@override final  String? avatar;

/// Create a copy of AuditActor
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AuditActorCopyWith<_AuditActor> get copyWith => __$AuditActorCopyWithImpl<_AuditActor>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AuditActor&&(identical(other.id, id) || other.id == id)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.userName, userName) || other.userName == userName)&&(identical(other.avatar, avatar) || other.avatar == avatar));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,displayName,userName,avatar);
}

@override
String toString() {
    return 'AuditActor(id: $id, displayName: $displayName, userName: $userName, avatar: $avatar)';
}


}

/// @nodoc
abstract mixin class _$AuditActorCopyWith<$Res> implements $AuditActorCopyWith<$Res> {
  factory _$AuditActorCopyWith(_AuditActor value, $Res Function(_AuditActor) _then) = __$AuditActorCopyWithImpl;
@override @useResult
$Res call({
 String id, String displayName, String userName, String? avatar
});




}
/// @nodoc
class __$AuditActorCopyWithImpl<$Res>
    implements _$AuditActorCopyWith<$Res> {
  __$AuditActorCopyWithImpl(this._self, this._then);

  final _AuditActor _self;
  final $Res Function(_AuditActor) _then;

/// Create a copy of AuditActor
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? displayName = null,Object? userName = null,Object? avatar = freezed,}) {
  return _then(_AuditActor(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,userName: null == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String,avatar: freezed == avatar ? _self.avatar : avatar // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$AuditLogEntry {

 String get id; String get action; String? get resource; String? get resourceId; Map<String, Object?> get metadata; DateTime? get createdAt; AuditActor? get actor;
/// Create a copy of AuditLogEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AuditLogEntryCopyWith<AuditLogEntry> get copyWith => _$AuditLogEntryCopyWithImpl<AuditLogEntry>(this as AuditLogEntry, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AuditLogEntry;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuditLogEntry&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.action, _this.action) || other.action == _this.action)&&(identical(other.resource, _this.resource) || other.resource == _this.resource)&&(identical(other.resourceId, _this.resourceId) || other.resourceId == _this.resourceId)&&const DeepCollectionEquality().equals(other.metadata, _this.metadata)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.actor, _this.actor) || other.actor == _this.actor));
}


@override
int get hashCode {
  final _this = this as AuditLogEntry;
  return Object.hash(runtimeType,_this.id,_this.action,_this.resource,_this.resourceId,const DeepCollectionEquality().hash(_this.metadata),_this.createdAt,_this.actor);
}

@override
String toString() {
  final _this = this as AuditLogEntry;
  return 'AuditLogEntry(id: ${_this.id}, action: ${_this.action}, resource: ${_this.resource}, resourceId: ${_this.resourceId}, metadata: ${_this.metadata}, createdAt: ${_this.createdAt}, actor: ${_this.actor})';
}


}

/// @nodoc
abstract mixin class $AuditLogEntryCopyWith<$Res>  {
  factory $AuditLogEntryCopyWith(AuditLogEntry value, $Res Function(AuditLogEntry) _then) = _$AuditLogEntryCopyWithImpl;
@useResult
$Res call({
 String id, String action, String? resource, String? resourceId, Map<String, Object?> metadata, DateTime? createdAt, AuditActor? actor
});


$AuditActorCopyWith<$Res>? get actor;

}
/// @nodoc
class _$AuditLogEntryCopyWithImpl<$Res>
    implements $AuditLogEntryCopyWith<$Res> {
  _$AuditLogEntryCopyWithImpl(this._self, this._then);

  final AuditLogEntry _self;
  final $Res Function(AuditLogEntry) _then;

/// Create a copy of AuditLogEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? action = null,Object? resource = freezed,Object? resourceId = freezed,Object? metadata = null,Object? createdAt = freezed,Object? actor = freezed,}) {
  return _then(AuditLogEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,resource: freezed == resource ? _self.resource : resource // ignore: cast_nullable_to_non_nullable
as String?,resourceId: freezed == resourceId ? _self.resourceId : resourceId // ignore: cast_nullable_to_non_nullable
as String?,metadata: null == metadata ? _self.metadata : metadata // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,actor: freezed == actor ? _self.actor : actor // ignore: cast_nullable_to_non_nullable
as AuditActor?,
  ));
}
/// Create a copy of AuditLogEntry
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AuditActorCopyWith<$Res>? get actor {
    if (_self.actor == null) {
    return null;
  }

  return $AuditActorCopyWith<$Res>(_self.actor!, (value) {
    return _then(_self.copyWith(actor: value));
  });
}
}


/// Adds pattern-matching-related methods to [AuditLogEntry].
extension AuditLogEntryPatterns on AuditLogEntry {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AuditLogEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AuditLogEntry() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AuditLogEntry value)  $default,){
final _that = this;
switch (_that) {
case _AuditLogEntry():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AuditLogEntry value)?  $default,){
final _that = this;
switch (_that) {
case _AuditLogEntry() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String action,  String? resource,  String? resourceId,  Map<String, Object?> metadata,  DateTime? createdAt,  AuditActor? actor)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AuditLogEntry() when $default != null:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String action,  String? resource,  String? resourceId,  Map<String, Object?> metadata,  DateTime? createdAt,  AuditActor? actor)  $default,) {final _that = this;
switch (_that) {
case _AuditLogEntry():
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String action,  String? resource,  String? resourceId,  Map<String, Object?> metadata,  DateTime? createdAt,  AuditActor? actor)?  $default,) {final _that = this;
switch (_that) {
case _AuditLogEntry() when $default != null:
return $default(_that.id,_that.action,_that.resource,_that.resourceId,_that.metadata,_that.createdAt,_that.actor);case _:
  return null;

}
}

}

/// @nodoc


class _AuditLogEntry implements AuditLogEntry {
  const _AuditLogEntry({required this.id, required this.action, this.resource, this.resourceId,  Map<String, Object?> metadata = const {}, this.createdAt, this.actor}): _metadata = metadata;
  

@override final  String id;
@override final  String action;
@override final  String? resource;
@override final  String? resourceId;
 final  Map<String, Object?> _metadata;
@override@JsonKey() Map<String, Object?> get metadata {
  if (_metadata is EqualUnmodifiableMapView) return _metadata;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_metadata);
}

@override final  DateTime? createdAt;
@override final  AuditActor? actor;

/// Create a copy of AuditLogEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AuditLogEntryCopyWith<_AuditLogEntry> get copyWith => __$AuditLogEntryCopyWithImpl<_AuditLogEntry>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AuditLogEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.action, action) || other.action == action)&&(identical(other.resource, resource) || other.resource == resource)&&(identical(other.resourceId, resourceId) || other.resourceId == resourceId)&&const DeepCollectionEquality().equals(other.metadata, _metadata)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.actor, actor) || other.actor == actor));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,action,resource,resourceId,const DeepCollectionEquality().hash(_metadata),createdAt,actor);
}

@override
String toString() {
    return 'AuditLogEntry(id: $id, action: $action, resource: $resource, resourceId: $resourceId, metadata: $metadata, createdAt: $createdAt, actor: $actor)';
}


}

/// @nodoc
abstract mixin class _$AuditLogEntryCopyWith<$Res> implements $AuditLogEntryCopyWith<$Res> {
  factory _$AuditLogEntryCopyWith(_AuditLogEntry value, $Res Function(_AuditLogEntry) _then) = __$AuditLogEntryCopyWithImpl;
@override @useResult
$Res call({
 String id, String action, String? resource, String? resourceId, Map<String, Object?> metadata, DateTime? createdAt, AuditActor? actor
});


@override $AuditActorCopyWith<$Res>? get actor;

}
/// @nodoc
class __$AuditLogEntryCopyWithImpl<$Res>
    implements _$AuditLogEntryCopyWith<$Res> {
  __$AuditLogEntryCopyWithImpl(this._self, this._then);

  final _AuditLogEntry _self;
  final $Res Function(_AuditLogEntry) _then;

/// Create a copy of AuditLogEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? action = null,Object? resource = freezed,Object? resourceId = freezed,Object? metadata = null,Object? createdAt = freezed,Object? actor = freezed,}) {
  return _then(_AuditLogEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,resource: freezed == resource ? _self.resource : resource // ignore: cast_nullable_to_non_nullable
as String?,resourceId: freezed == resourceId ? _self.resourceId : resourceId // ignore: cast_nullable_to_non_nullable
as String?,metadata: null == metadata ? _self._metadata : metadata // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,actor: freezed == actor ? _self.actor : actor // ignore: cast_nullable_to_non_nullable
as AuditActor?,
  ));
}

/// Create a copy of AuditLogEntry
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AuditActorCopyWith<$Res>? get actor {
    if (_self.actor == null) {
    return null;
  }

  return $AuditActorCopyWith<$Res>(_self.actor!, (value) {
    return _then(_self.copyWith(actor: value));
  });
}
}

// dart format on
