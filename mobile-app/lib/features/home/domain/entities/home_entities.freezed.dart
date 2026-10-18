// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'home_entities.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$UserActivityStats {

 int get joinedCommunities; int get userPosts; int get userBusinesses; int get userEvents; int get userJobs;
/// Create a copy of UserActivityStats
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UserActivityStatsCopyWith<UserActivityStats> get copyWith => _$UserActivityStatsCopyWithImpl<UserActivityStats>(this as UserActivityStats, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as UserActivityStats;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UserActivityStats&&(identical(other.joinedCommunities, _this.joinedCommunities) || other.joinedCommunities == _this.joinedCommunities)&&(identical(other.userPosts, _this.userPosts) || other.userPosts == _this.userPosts)&&(identical(other.userBusinesses, _this.userBusinesses) || other.userBusinesses == _this.userBusinesses)&&(identical(other.userEvents, _this.userEvents) || other.userEvents == _this.userEvents)&&(identical(other.userJobs, _this.userJobs) || other.userJobs == _this.userJobs));
}


@override
int get hashCode {
  final _this = this as UserActivityStats;
  return Object.hash(runtimeType,_this.joinedCommunities,_this.userPosts,_this.userBusinesses,_this.userEvents,_this.userJobs);
}

@override
String toString() {
  final _this = this as UserActivityStats;
  return 'UserActivityStats(joinedCommunities: ${_this.joinedCommunities}, userPosts: ${_this.userPosts}, userBusinesses: ${_this.userBusinesses}, userEvents: ${_this.userEvents}, userJobs: ${_this.userJobs})';
}


}

/// @nodoc
abstract mixin class $UserActivityStatsCopyWith<$Res>  {
  factory $UserActivityStatsCopyWith(UserActivityStats value, $Res Function(UserActivityStats) _then) = _$UserActivityStatsCopyWithImpl;
@useResult
$Res call({
 int joinedCommunities, int userPosts, int userBusinesses, int userEvents, int userJobs
});




}
/// @nodoc
class _$UserActivityStatsCopyWithImpl<$Res>
    implements $UserActivityStatsCopyWith<$Res> {
  _$UserActivityStatsCopyWithImpl(this._self, this._then);

  final UserActivityStats _self;
  final $Res Function(UserActivityStats) _then;

/// Create a copy of UserActivityStats
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? joinedCommunities = null,Object? userPosts = null,Object? userBusinesses = null,Object? userEvents = null,Object? userJobs = null,}) {
  return _then(UserActivityStats(
joinedCommunities: null == joinedCommunities ? _self.joinedCommunities : joinedCommunities // ignore: cast_nullable_to_non_nullable
as int,userPosts: null == userPosts ? _self.userPosts : userPosts // ignore: cast_nullable_to_non_nullable
as int,userBusinesses: null == userBusinesses ? _self.userBusinesses : userBusinesses // ignore: cast_nullable_to_non_nullable
as int,userEvents: null == userEvents ? _self.userEvents : userEvents // ignore: cast_nullable_to_non_nullable
as int,userJobs: null == userJobs ? _self.userJobs : userJobs // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [UserActivityStats].
extension UserActivityStatsPatterns on UserActivityStats {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _UserActivityStats value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _UserActivityStats() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _UserActivityStats value)  $default,){
final _that = this;
switch (_that) {
case _UserActivityStats():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _UserActivityStats value)?  $default,){
final _that = this;
switch (_that) {
case _UserActivityStats() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int joinedCommunities,  int userPosts,  int userBusinesses,  int userEvents,  int userJobs)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _UserActivityStats() when $default != null:
return $default(_that.joinedCommunities,_that.userPosts,_that.userBusinesses,_that.userEvents,_that.userJobs);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int joinedCommunities,  int userPosts,  int userBusinesses,  int userEvents,  int userJobs)  $default,) {final _that = this;
switch (_that) {
case _UserActivityStats():
return $default(_that.joinedCommunities,_that.userPosts,_that.userBusinesses,_that.userEvents,_that.userJobs);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int joinedCommunities,  int userPosts,  int userBusinesses,  int userEvents,  int userJobs)?  $default,) {final _that = this;
switch (_that) {
case _UserActivityStats() when $default != null:
return $default(_that.joinedCommunities,_that.userPosts,_that.userBusinesses,_that.userEvents,_that.userJobs);case _:
  return null;

}
}

}

/// @nodoc


class _UserActivityStats implements UserActivityStats {
  const _UserActivityStats({this.joinedCommunities = 0, this.userPosts = 0, this.userBusinesses = 0, this.userEvents = 0, this.userJobs = 0});
  

@override@JsonKey() final  int joinedCommunities;
@override@JsonKey() final  int userPosts;
@override@JsonKey() final  int userBusinesses;
@override@JsonKey() final  int userEvents;
@override@JsonKey() final  int userJobs;

/// Create a copy of UserActivityStats
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UserActivityStatsCopyWith<_UserActivityStats> get copyWith => __$UserActivityStatsCopyWithImpl<_UserActivityStats>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _UserActivityStats&&(identical(other.joinedCommunities, joinedCommunities) || other.joinedCommunities == joinedCommunities)&&(identical(other.userPosts, userPosts) || other.userPosts == userPosts)&&(identical(other.userBusinesses, userBusinesses) || other.userBusinesses == userBusinesses)&&(identical(other.userEvents, userEvents) || other.userEvents == userEvents)&&(identical(other.userJobs, userJobs) || other.userJobs == userJobs));
}


@override
int get hashCode {
    return Object.hash(runtimeType,joinedCommunities,userPosts,userBusinesses,userEvents,userJobs);
}

@override
String toString() {
    return 'UserActivityStats(joinedCommunities: $joinedCommunities, userPosts: $userPosts, userBusinesses: $userBusinesses, userEvents: $userEvents, userJobs: $userJobs)';
}


}

/// @nodoc
abstract mixin class _$UserActivityStatsCopyWith<$Res> implements $UserActivityStatsCopyWith<$Res> {
  factory _$UserActivityStatsCopyWith(_UserActivityStats value, $Res Function(_UserActivityStats) _then) = __$UserActivityStatsCopyWithImpl;
@override @useResult
$Res call({
 int joinedCommunities, int userPosts, int userBusinesses, int userEvents, int userJobs
});




}
/// @nodoc
class __$UserActivityStatsCopyWithImpl<$Res>
    implements _$UserActivityStatsCopyWith<$Res> {
  __$UserActivityStatsCopyWithImpl(this._self, this._then);

  final _UserActivityStats _self;
  final $Res Function(_UserActivityStats) _then;

/// Create a copy of UserActivityStats
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? joinedCommunities = null,Object? userPosts = null,Object? userBusinesses = null,Object? userEvents = null,Object? userJobs = null,}) {
  return _then(_UserActivityStats(
joinedCommunities: null == joinedCommunities ? _self.joinedCommunities : joinedCommunities // ignore: cast_nullable_to_non_nullable
as int,userPosts: null == userPosts ? _self.userPosts : userPosts // ignore: cast_nullable_to_non_nullable
as int,userBusinesses: null == userBusinesses ? _self.userBusinesses : userBusinesses // ignore: cast_nullable_to_non_nullable
as int,userEvents: null == userEvents ? _self.userEvents : userEvents // ignore: cast_nullable_to_non_nullable
as int,userJobs: null == userJobs ? _self.userJobs : userJobs // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$JobSummary {

 String get id; String get title; String? get companyName; String? get companyLogo; String? get workMode; int? get salaryMin; int? get salaryMax; String? get salaryCurrency; bool get salaryHidden; String? get city; String? get country; DateTime? get createdAt;
/// Create a copy of JobSummary
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JobSummaryCopyWith<JobSummary> get copyWith => _$JobSummaryCopyWithImpl<JobSummary>(this as JobSummary, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as JobSummary;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JobSummary&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.companyName, _this.companyName) || other.companyName == _this.companyName)&&(identical(other.companyLogo, _this.companyLogo) || other.companyLogo == _this.companyLogo)&&(identical(other.workMode, _this.workMode) || other.workMode == _this.workMode)&&(identical(other.salaryMin, _this.salaryMin) || other.salaryMin == _this.salaryMin)&&(identical(other.salaryMax, _this.salaryMax) || other.salaryMax == _this.salaryMax)&&(identical(other.salaryCurrency, _this.salaryCurrency) || other.salaryCurrency == _this.salaryCurrency)&&(identical(other.salaryHidden, _this.salaryHidden) || other.salaryHidden == _this.salaryHidden)&&(identical(other.city, _this.city) || other.city == _this.city)&&(identical(other.country, _this.country) || other.country == _this.country)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as JobSummary;
  return Object.hash(runtimeType,_this.id,_this.title,_this.companyName,_this.companyLogo,_this.workMode,_this.salaryMin,_this.salaryMax,_this.salaryCurrency,_this.salaryHidden,_this.city,_this.country,_this.createdAt);
}

@override
String toString() {
  final _this = this as JobSummary;
  return 'JobSummary(id: ${_this.id}, title: ${_this.title}, companyName: ${_this.companyName}, companyLogo: ${_this.companyLogo}, workMode: ${_this.workMode}, salaryMin: ${_this.salaryMin}, salaryMax: ${_this.salaryMax}, salaryCurrency: ${_this.salaryCurrency}, salaryHidden: ${_this.salaryHidden}, city: ${_this.city}, country: ${_this.country}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $JobSummaryCopyWith<$Res>  {
  factory $JobSummaryCopyWith(JobSummary value, $Res Function(JobSummary) _then) = _$JobSummaryCopyWithImpl;
@useResult
$Res call({
 String id, String title, String? companyName, String? companyLogo, String? workMode, int? salaryMin, int? salaryMax, String? salaryCurrency, bool salaryHidden, String? city, String? country, DateTime? createdAt
});




}
/// @nodoc
class _$JobSummaryCopyWithImpl<$Res>
    implements $JobSummaryCopyWith<$Res> {
  _$JobSummaryCopyWithImpl(this._self, this._then);

  final JobSummary _self;
  final $Res Function(JobSummary) _then;

/// Create a copy of JobSummary
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? title = null,Object? companyName = freezed,Object? companyLogo = freezed,Object? workMode = freezed,Object? salaryMin = freezed,Object? salaryMax = freezed,Object? salaryCurrency = freezed,Object? salaryHidden = null,Object? city = freezed,Object? country = freezed,Object? createdAt = freezed,}) {
  return _then(JobSummary(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,companyName: freezed == companyName ? _self.companyName : companyName // ignore: cast_nullable_to_non_nullable
as String?,companyLogo: freezed == companyLogo ? _self.companyLogo : companyLogo // ignore: cast_nullable_to_non_nullable
as String?,workMode: freezed == workMode ? _self.workMode : workMode // ignore: cast_nullable_to_non_nullable
as String?,salaryMin: freezed == salaryMin ? _self.salaryMin : salaryMin // ignore: cast_nullable_to_non_nullable
as int?,salaryMax: freezed == salaryMax ? _self.salaryMax : salaryMax // ignore: cast_nullable_to_non_nullable
as int?,salaryCurrency: freezed == salaryCurrency ? _self.salaryCurrency : salaryCurrency // ignore: cast_nullable_to_non_nullable
as String?,salaryHidden: null == salaryHidden ? _self.salaryHidden : salaryHidden // ignore: cast_nullable_to_non_nullable
as bool,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [JobSummary].
extension JobSummaryPatterns on JobSummary {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _JobSummary value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _JobSummary() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _JobSummary value)  $default,){
final _that = this;
switch (_that) {
case _JobSummary():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _JobSummary value)?  $default,){
final _that = this;
switch (_that) {
case _JobSummary() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String title,  String? companyName,  String? companyLogo,  String? workMode,  int? salaryMin,  int? salaryMax,  String? salaryCurrency,  bool salaryHidden,  String? city,  String? country,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _JobSummary() when $default != null:
return $default(_that.id,_that.title,_that.companyName,_that.companyLogo,_that.workMode,_that.salaryMin,_that.salaryMax,_that.salaryCurrency,_that.salaryHidden,_that.city,_that.country,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String title,  String? companyName,  String? companyLogo,  String? workMode,  int? salaryMin,  int? salaryMax,  String? salaryCurrency,  bool salaryHidden,  String? city,  String? country,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _JobSummary():
return $default(_that.id,_that.title,_that.companyName,_that.companyLogo,_that.workMode,_that.salaryMin,_that.salaryMax,_that.salaryCurrency,_that.salaryHidden,_that.city,_that.country,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String title,  String? companyName,  String? companyLogo,  String? workMode,  int? salaryMin,  int? salaryMax,  String? salaryCurrency,  bool salaryHidden,  String? city,  String? country,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _JobSummary() when $default != null:
return $default(_that.id,_that.title,_that.companyName,_that.companyLogo,_that.workMode,_that.salaryMin,_that.salaryMax,_that.salaryCurrency,_that.salaryHidden,_that.city,_that.country,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _JobSummary extends JobSummary {
  const _JobSummary({required this.id, required this.title, this.companyName, this.companyLogo, this.workMode, this.salaryMin, this.salaryMax, this.salaryCurrency, this.salaryHidden = false, this.city, this.country, this.createdAt}): super._();
  

@override final  String id;
@override final  String title;
@override final  String? companyName;
@override final  String? companyLogo;
@override final  String? workMode;
@override final  int? salaryMin;
@override final  int? salaryMax;
@override final  String? salaryCurrency;
@override@JsonKey() final  bool salaryHidden;
@override final  String? city;
@override final  String? country;
@override final  DateTime? createdAt;

/// Create a copy of JobSummary
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$JobSummaryCopyWith<_JobSummary> get copyWith => __$JobSummaryCopyWithImpl<_JobSummary>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _JobSummary&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&(identical(other.companyName, companyName) || other.companyName == companyName)&&(identical(other.companyLogo, companyLogo) || other.companyLogo == companyLogo)&&(identical(other.workMode, workMode) || other.workMode == workMode)&&(identical(other.salaryMin, salaryMin) || other.salaryMin == salaryMin)&&(identical(other.salaryMax, salaryMax) || other.salaryMax == salaryMax)&&(identical(other.salaryCurrency, salaryCurrency) || other.salaryCurrency == salaryCurrency)&&(identical(other.salaryHidden, salaryHidden) || other.salaryHidden == salaryHidden)&&(identical(other.city, city) || other.city == city)&&(identical(other.country, country) || other.country == country)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,title,companyName,companyLogo,workMode,salaryMin,salaryMax,salaryCurrency,salaryHidden,city,country,createdAt);
}

@override
String toString() {
    return 'JobSummary(id: $id, title: $title, companyName: $companyName, companyLogo: $companyLogo, workMode: $workMode, salaryMin: $salaryMin, salaryMax: $salaryMax, salaryCurrency: $salaryCurrency, salaryHidden: $salaryHidden, city: $city, country: $country, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$JobSummaryCopyWith<$Res> implements $JobSummaryCopyWith<$Res> {
  factory _$JobSummaryCopyWith(_JobSummary value, $Res Function(_JobSummary) _then) = __$JobSummaryCopyWithImpl;
@override @useResult
$Res call({
 String id, String title, String? companyName, String? companyLogo, String? workMode, int? salaryMin, int? salaryMax, String? salaryCurrency, bool salaryHidden, String? city, String? country, DateTime? createdAt
});




}
/// @nodoc
class __$JobSummaryCopyWithImpl<$Res>
    implements _$JobSummaryCopyWith<$Res> {
  __$JobSummaryCopyWithImpl(this._self, this._then);

  final _JobSummary _self;
  final $Res Function(_JobSummary) _then;

/// Create a copy of JobSummary
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? title = null,Object? companyName = freezed,Object? companyLogo = freezed,Object? workMode = freezed,Object? salaryMin = freezed,Object? salaryMax = freezed,Object? salaryCurrency = freezed,Object? salaryHidden = null,Object? city = freezed,Object? country = freezed,Object? createdAt = freezed,}) {
  return _then(_JobSummary(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,companyName: freezed == companyName ? _self.companyName : companyName // ignore: cast_nullable_to_non_nullable
as String?,companyLogo: freezed == companyLogo ? _self.companyLogo : companyLogo // ignore: cast_nullable_to_non_nullable
as String?,workMode: freezed == workMode ? _self.workMode : workMode // ignore: cast_nullable_to_non_nullable
as String?,salaryMin: freezed == salaryMin ? _self.salaryMin : salaryMin // ignore: cast_nullable_to_non_nullable
as int?,salaryMax: freezed == salaryMax ? _self.salaryMax : salaryMax // ignore: cast_nullable_to_non_nullable
as int?,salaryCurrency: freezed == salaryCurrency ? _self.salaryCurrency : salaryCurrency // ignore: cast_nullable_to_non_nullable
as String?,salaryHidden: null == salaryHidden ? _self.salaryHidden : salaryHidden // ignore: cast_nullable_to_non_nullable
as bool,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$CommunitySuggestion {

 String get id; String get name; String? get image; String? get categoryName; int get memberCount;
/// Create a copy of CommunitySuggestion
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunitySuggestionCopyWith<CommunitySuggestion> get copyWith => _$CommunitySuggestionCopyWithImpl<CommunitySuggestion>(this as CommunitySuggestion, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as CommunitySuggestion;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunitySuggestion&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.image, _this.image) || other.image == _this.image)&&(identical(other.categoryName, _this.categoryName) || other.categoryName == _this.categoryName)&&(identical(other.memberCount, _this.memberCount) || other.memberCount == _this.memberCount));
}


@override
int get hashCode {
  final _this = this as CommunitySuggestion;
  return Object.hash(runtimeType,_this.id,_this.name,_this.image,_this.categoryName,_this.memberCount);
}

@override
String toString() {
  final _this = this as CommunitySuggestion;
  return 'CommunitySuggestion(id: ${_this.id}, name: ${_this.name}, image: ${_this.image}, categoryName: ${_this.categoryName}, memberCount: ${_this.memberCount})';
}


}

/// @nodoc
abstract mixin class $CommunitySuggestionCopyWith<$Res>  {
  factory $CommunitySuggestionCopyWith(CommunitySuggestion value, $Res Function(CommunitySuggestion) _then) = _$CommunitySuggestionCopyWithImpl;
@useResult
$Res call({
 String id, String name, String? image, String? categoryName, int memberCount
});




}
/// @nodoc
class _$CommunitySuggestionCopyWithImpl<$Res>
    implements $CommunitySuggestionCopyWith<$Res> {
  _$CommunitySuggestionCopyWithImpl(this._self, this._then);

  final CommunitySuggestion _self;
  final $Res Function(CommunitySuggestion) _then;

/// Create a copy of CommunitySuggestion
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? image = freezed,Object? categoryName = freezed,Object? memberCount = null,}) {
  return _then(CommunitySuggestion(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,image: freezed == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String?,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [CommunitySuggestion].
extension CommunitySuggestionPatterns on CommunitySuggestion {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunitySuggestion value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunitySuggestion() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunitySuggestion value)  $default,){
final _that = this;
switch (_that) {
case _CommunitySuggestion():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunitySuggestion value)?  $default,){
final _that = this;
switch (_that) {
case _CommunitySuggestion() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String? image,  String? categoryName,  int memberCount)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunitySuggestion() when $default != null:
return $default(_that.id,_that.name,_that.image,_that.categoryName,_that.memberCount);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String? image,  String? categoryName,  int memberCount)  $default,) {final _that = this;
switch (_that) {
case _CommunitySuggestion():
return $default(_that.id,_that.name,_that.image,_that.categoryName,_that.memberCount);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String? image,  String? categoryName,  int memberCount)?  $default,) {final _that = this;
switch (_that) {
case _CommunitySuggestion() when $default != null:
return $default(_that.id,_that.name,_that.image,_that.categoryName,_that.memberCount);case _:
  return null;

}
}

}

/// @nodoc


class _CommunitySuggestion implements CommunitySuggestion {
  const _CommunitySuggestion({required this.id, required this.name, this.image, this.categoryName, this.memberCount = 0});
  

@override final  String id;
@override final  String name;
@override final  String? image;
@override final  String? categoryName;
@override@JsonKey() final  int memberCount;

/// Create a copy of CommunitySuggestion
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunitySuggestionCopyWith<_CommunitySuggestion> get copyWith => __$CommunitySuggestionCopyWithImpl<_CommunitySuggestion>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunitySuggestion&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.image, image) || other.image == image)&&(identical(other.categoryName, categoryName) || other.categoryName == categoryName)&&(identical(other.memberCount, memberCount) || other.memberCount == memberCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,image,categoryName,memberCount);
}

@override
String toString() {
    return 'CommunitySuggestion(id: $id, name: $name, image: $image, categoryName: $categoryName, memberCount: $memberCount)';
}


}

/// @nodoc
abstract mixin class _$CommunitySuggestionCopyWith<$Res> implements $CommunitySuggestionCopyWith<$Res> {
  factory _$CommunitySuggestionCopyWith(_CommunitySuggestion value, $Res Function(_CommunitySuggestion) _then) = __$CommunitySuggestionCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String? image, String? categoryName, int memberCount
});




}
/// @nodoc
class __$CommunitySuggestionCopyWithImpl<$Res>
    implements _$CommunitySuggestionCopyWith<$Res> {
  __$CommunitySuggestionCopyWithImpl(this._self, this._then);

  final _CommunitySuggestion _self;
  final $Res Function(_CommunitySuggestion) _then;

/// Create a copy of CommunitySuggestion
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? image = freezed,Object? categoryName = freezed,Object? memberCount = null,}) {
  return _then(_CommunitySuggestion(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,image: freezed == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String?,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$EventSummary {

 String get id; String get title; DateTime? get eventDate; String? get eventTime; String? get category; String? get mode; String? get location; String? get address; String? get image;
/// Create a copy of EventSummary
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EventSummaryCopyWith<EventSummary> get copyWith => _$EventSummaryCopyWithImpl<EventSummary>(this as EventSummary, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as EventSummary;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EventSummary&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.eventDate, _this.eventDate) || other.eventDate == _this.eventDate)&&(identical(other.eventTime, _this.eventTime) || other.eventTime == _this.eventTime)&&(identical(other.category, _this.category) || other.category == _this.category)&&(identical(other.mode, _this.mode) || other.mode == _this.mode)&&(identical(other.location, _this.location) || other.location == _this.location)&&(identical(other.address, _this.address) || other.address == _this.address)&&(identical(other.image, _this.image) || other.image == _this.image));
}


@override
int get hashCode {
  final _this = this as EventSummary;
  return Object.hash(runtimeType,_this.id,_this.title,_this.eventDate,_this.eventTime,_this.category,_this.mode,_this.location,_this.address,_this.image);
}

@override
String toString() {
  final _this = this as EventSummary;
  return 'EventSummary(id: ${_this.id}, title: ${_this.title}, eventDate: ${_this.eventDate}, eventTime: ${_this.eventTime}, category: ${_this.category}, mode: ${_this.mode}, location: ${_this.location}, address: ${_this.address}, image: ${_this.image})';
}


}

/// @nodoc
abstract mixin class $EventSummaryCopyWith<$Res>  {
  factory $EventSummaryCopyWith(EventSummary value, $Res Function(EventSummary) _then) = _$EventSummaryCopyWithImpl;
@useResult
$Res call({
 String id, String title, DateTime? eventDate, String? eventTime, String? category, String? mode, String? location, String? address, String? image
});




}
/// @nodoc
class _$EventSummaryCopyWithImpl<$Res>
    implements $EventSummaryCopyWith<$Res> {
  _$EventSummaryCopyWithImpl(this._self, this._then);

  final EventSummary _self;
  final $Res Function(EventSummary) _then;

/// Create a copy of EventSummary
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? title = null,Object? eventDate = freezed,Object? eventTime = freezed,Object? category = freezed,Object? mode = freezed,Object? location = freezed,Object? address = freezed,Object? image = freezed,}) {
  return _then(EventSummary(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,eventDate: freezed == eventDate ? _self.eventDate : eventDate // ignore: cast_nullable_to_non_nullable
as DateTime?,eventTime: freezed == eventTime ? _self.eventTime : eventTime // ignore: cast_nullable_to_non_nullable
as String?,category: freezed == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String?,mode: freezed == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as String?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,address: freezed == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String?,image: freezed == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [EventSummary].
extension EventSummaryPatterns on EventSummary {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _EventSummary value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _EventSummary() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _EventSummary value)  $default,){
final _that = this;
switch (_that) {
case _EventSummary():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _EventSummary value)?  $default,){
final _that = this;
switch (_that) {
case _EventSummary() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String title,  DateTime? eventDate,  String? eventTime,  String? category,  String? mode,  String? location,  String? address,  String? image)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _EventSummary() when $default != null:
return $default(_that.id,_that.title,_that.eventDate,_that.eventTime,_that.category,_that.mode,_that.location,_that.address,_that.image);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String title,  DateTime? eventDate,  String? eventTime,  String? category,  String? mode,  String? location,  String? address,  String? image)  $default,) {final _that = this;
switch (_that) {
case _EventSummary():
return $default(_that.id,_that.title,_that.eventDate,_that.eventTime,_that.category,_that.mode,_that.location,_that.address,_that.image);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String title,  DateTime? eventDate,  String? eventTime,  String? category,  String? mode,  String? location,  String? address,  String? image)?  $default,) {final _that = this;
switch (_that) {
case _EventSummary() when $default != null:
return $default(_that.id,_that.title,_that.eventDate,_that.eventTime,_that.category,_that.mode,_that.location,_that.address,_that.image);case _:
  return null;

}
}

}

/// @nodoc


class _EventSummary extends EventSummary {
  const _EventSummary({required this.id, required this.title, this.eventDate, this.eventTime, this.category, this.mode, this.location, this.address, this.image}): super._();
  

@override final  String id;
@override final  String title;
@override final  DateTime? eventDate;
@override final  String? eventTime;
@override final  String? category;
@override final  String? mode;
@override final  String? location;
@override final  String? address;
@override final  String? image;

/// Create a copy of EventSummary
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$EventSummaryCopyWith<_EventSummary> get copyWith => __$EventSummaryCopyWithImpl<_EventSummary>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _EventSummary&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&(identical(other.eventDate, eventDate) || other.eventDate == eventDate)&&(identical(other.eventTime, eventTime) || other.eventTime == eventTime)&&(identical(other.category, category) || other.category == category)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.location, location) || other.location == location)&&(identical(other.address, address) || other.address == address)&&(identical(other.image, image) || other.image == image));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,title,eventDate,eventTime,category,mode,location,address,image);
}

@override
String toString() {
    return 'EventSummary(id: $id, title: $title, eventDate: $eventDate, eventTime: $eventTime, category: $category, mode: $mode, location: $location, address: $address, image: $image)';
}


}

/// @nodoc
abstract mixin class _$EventSummaryCopyWith<$Res> implements $EventSummaryCopyWith<$Res> {
  factory _$EventSummaryCopyWith(_EventSummary value, $Res Function(_EventSummary) _then) = __$EventSummaryCopyWithImpl;
@override @useResult
$Res call({
 String id, String title, DateTime? eventDate, String? eventTime, String? category, String? mode, String? location, String? address, String? image
});




}
/// @nodoc
class __$EventSummaryCopyWithImpl<$Res>
    implements _$EventSummaryCopyWith<$Res> {
  __$EventSummaryCopyWithImpl(this._self, this._then);

  final _EventSummary _self;
  final $Res Function(_EventSummary) _then;

/// Create a copy of EventSummary
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? title = null,Object? eventDate = freezed,Object? eventTime = freezed,Object? category = freezed,Object? mode = freezed,Object? location = freezed,Object? address = freezed,Object? image = freezed,}) {
  return _then(_EventSummary(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,eventDate: freezed == eventDate ? _self.eventDate : eventDate // ignore: cast_nullable_to_non_nullable
as DateTime?,eventTime: freezed == eventTime ? _self.eventTime : eventTime // ignore: cast_nullable_to_non_nullable
as String?,category: freezed == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String?,mode: freezed == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as String?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,address: freezed == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String?,image: freezed == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$BusinessSummary {

 String get id; String get name; String? get logo; String? get categoryName; String? get city;
/// Create a copy of BusinessSummary
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BusinessSummaryCopyWith<BusinessSummary> get copyWith => _$BusinessSummaryCopyWithImpl<BusinessSummary>(this as BusinessSummary, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BusinessSummary;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BusinessSummary&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.logo, _this.logo) || other.logo == _this.logo)&&(identical(other.categoryName, _this.categoryName) || other.categoryName == _this.categoryName)&&(identical(other.city, _this.city) || other.city == _this.city));
}


@override
int get hashCode {
  final _this = this as BusinessSummary;
  return Object.hash(runtimeType,_this.id,_this.name,_this.logo,_this.categoryName,_this.city);
}

@override
String toString() {
  final _this = this as BusinessSummary;
  return 'BusinessSummary(id: ${_this.id}, name: ${_this.name}, logo: ${_this.logo}, categoryName: ${_this.categoryName}, city: ${_this.city})';
}


}

/// @nodoc
abstract mixin class $BusinessSummaryCopyWith<$Res>  {
  factory $BusinessSummaryCopyWith(BusinessSummary value, $Res Function(BusinessSummary) _then) = _$BusinessSummaryCopyWithImpl;
@useResult
$Res call({
 String id, String name, String? logo, String? categoryName, String? city
});




}
/// @nodoc
class _$BusinessSummaryCopyWithImpl<$Res>
    implements $BusinessSummaryCopyWith<$Res> {
  _$BusinessSummaryCopyWithImpl(this._self, this._then);

  final BusinessSummary _self;
  final $Res Function(BusinessSummary) _then;

/// Create a copy of BusinessSummary
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? logo = freezed,Object? categoryName = freezed,Object? city = freezed,}) {
  return _then(BusinessSummary(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,logo: freezed == logo ? _self.logo : logo // ignore: cast_nullable_to_non_nullable
as String?,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [BusinessSummary].
extension BusinessSummaryPatterns on BusinessSummary {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BusinessSummary value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BusinessSummary() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BusinessSummary value)  $default,){
final _that = this;
switch (_that) {
case _BusinessSummary():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BusinessSummary value)?  $default,){
final _that = this;
switch (_that) {
case _BusinessSummary() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String? logo,  String? categoryName,  String? city)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BusinessSummary() when $default != null:
return $default(_that.id,_that.name,_that.logo,_that.categoryName,_that.city);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String? logo,  String? categoryName,  String? city)  $default,) {final _that = this;
switch (_that) {
case _BusinessSummary():
return $default(_that.id,_that.name,_that.logo,_that.categoryName,_that.city);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String? logo,  String? categoryName,  String? city)?  $default,) {final _that = this;
switch (_that) {
case _BusinessSummary() when $default != null:
return $default(_that.id,_that.name,_that.logo,_that.categoryName,_that.city);case _:
  return null;

}
}

}

/// @nodoc


class _BusinessSummary extends BusinessSummary {
  const _BusinessSummary({required this.id, required this.name, this.logo, this.categoryName, this.city}): super._();
  

@override final  String id;
@override final  String name;
@override final  String? logo;
@override final  String? categoryName;
@override final  String? city;

/// Create a copy of BusinessSummary
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BusinessSummaryCopyWith<_BusinessSummary> get copyWith => __$BusinessSummaryCopyWithImpl<_BusinessSummary>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BusinessSummary&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.logo, logo) || other.logo == logo)&&(identical(other.categoryName, categoryName) || other.categoryName == categoryName)&&(identical(other.city, city) || other.city == city));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,logo,categoryName,city);
}

@override
String toString() {
    return 'BusinessSummary(id: $id, name: $name, logo: $logo, categoryName: $categoryName, city: $city)';
}


}

/// @nodoc
abstract mixin class _$BusinessSummaryCopyWith<$Res> implements $BusinessSummaryCopyWith<$Res> {
  factory _$BusinessSummaryCopyWith(_BusinessSummary value, $Res Function(_BusinessSummary) _then) = __$BusinessSummaryCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String? logo, String? categoryName, String? city
});




}
/// @nodoc
class __$BusinessSummaryCopyWithImpl<$Res>
    implements _$BusinessSummaryCopyWith<$Res> {
  __$BusinessSummaryCopyWithImpl(this._self, this._then);

  final _BusinessSummary _self;
  final $Res Function(_BusinessSummary) _then;

/// Create a copy of BusinessSummary
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? logo = freezed,Object? categoryName = freezed,Object? city = freezed,}) {
  return _then(_BusinessSummary(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,logo: freezed == logo ? _self.logo : logo // ignore: cast_nullable_to_non_nullable
as String?,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
