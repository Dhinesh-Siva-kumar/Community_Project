// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'home_dtos.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$UserActivityStatsDto {

 int get joinedCommunities; int get userPosts; int get userBusinesses; int get userEvents; int get userJobs;
/// Create a copy of UserActivityStatsDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UserActivityStatsDtoCopyWith<UserActivityStatsDto> get copyWith => _$UserActivityStatsDtoCopyWithImpl<UserActivityStatsDto>(this as UserActivityStatsDto, _$identity);

  /// Serializes this UserActivityStatsDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as UserActivityStatsDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UserActivityStatsDto&&(identical(other.joinedCommunities, _this.joinedCommunities) || other.joinedCommunities == _this.joinedCommunities)&&(identical(other.userPosts, _this.userPosts) || other.userPosts == _this.userPosts)&&(identical(other.userBusinesses, _this.userBusinesses) || other.userBusinesses == _this.userBusinesses)&&(identical(other.userEvents, _this.userEvents) || other.userEvents == _this.userEvents)&&(identical(other.userJobs, _this.userJobs) || other.userJobs == _this.userJobs));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as UserActivityStatsDto;
  return Object.hash(runtimeType,_this.joinedCommunities,_this.userPosts,_this.userBusinesses,_this.userEvents,_this.userJobs);
}

@override
String toString() {
  final _this = this as UserActivityStatsDto;
  return 'UserActivityStatsDto(joinedCommunities: ${_this.joinedCommunities}, userPosts: ${_this.userPosts}, userBusinesses: ${_this.userBusinesses}, userEvents: ${_this.userEvents}, userJobs: ${_this.userJobs})';
}


}

/// @nodoc
abstract mixin class $UserActivityStatsDtoCopyWith<$Res>  {
  factory $UserActivityStatsDtoCopyWith(UserActivityStatsDto value, $Res Function(UserActivityStatsDto) _then) = _$UserActivityStatsDtoCopyWithImpl;
@useResult
$Res call({
 int joinedCommunities, int userPosts, int userBusinesses, int userEvents, int userJobs
});




}
/// @nodoc
class _$UserActivityStatsDtoCopyWithImpl<$Res>
    implements $UserActivityStatsDtoCopyWith<$Res> {
  _$UserActivityStatsDtoCopyWithImpl(this._self, this._then);

  final UserActivityStatsDto _self;
  final $Res Function(UserActivityStatsDto) _then;

/// Create a copy of UserActivityStatsDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? joinedCommunities = null,Object? userPosts = null,Object? userBusinesses = null,Object? userEvents = null,Object? userJobs = null,}) {
  return _then(UserActivityStatsDto(
joinedCommunities: null == joinedCommunities ? _self.joinedCommunities : joinedCommunities // ignore: cast_nullable_to_non_nullable
as int,userPosts: null == userPosts ? _self.userPosts : userPosts // ignore: cast_nullable_to_non_nullable
as int,userBusinesses: null == userBusinesses ? _self.userBusinesses : userBusinesses // ignore: cast_nullable_to_non_nullable
as int,userEvents: null == userEvents ? _self.userEvents : userEvents // ignore: cast_nullable_to_non_nullable
as int,userJobs: null == userJobs ? _self.userJobs : userJobs // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [UserActivityStatsDto].
extension UserActivityStatsDtoPatterns on UserActivityStatsDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _UserActivityStatsDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _UserActivityStatsDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _UserActivityStatsDto value)  $default,){
final _that = this;
switch (_that) {
case _UserActivityStatsDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _UserActivityStatsDto value)?  $default,){
final _that = this;
switch (_that) {
case _UserActivityStatsDto() when $default != null:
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
case _UserActivityStatsDto() when $default != null:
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
case _UserActivityStatsDto():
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
case _UserActivityStatsDto() when $default != null:
return $default(_that.joinedCommunities,_that.userPosts,_that.userBusinesses,_that.userEvents,_that.userJobs);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _UserActivityStatsDto extends UserActivityStatsDto {
  const _UserActivityStatsDto({this.joinedCommunities = 0, this.userPosts = 0, this.userBusinesses = 0, this.userEvents = 0, this.userJobs = 0}): super._();
  factory _UserActivityStatsDto.fromJson(Map<String, dynamic> json) => _$UserActivityStatsDtoFromJson(json);

@override@JsonKey() final  int joinedCommunities;
@override@JsonKey() final  int userPosts;
@override@JsonKey() final  int userBusinesses;
@override@JsonKey() final  int userEvents;
@override@JsonKey() final  int userJobs;

/// Create a copy of UserActivityStatsDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UserActivityStatsDtoCopyWith<_UserActivityStatsDto> get copyWith => __$UserActivityStatsDtoCopyWithImpl<_UserActivityStatsDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$UserActivityStatsDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _UserActivityStatsDto&&(identical(other.joinedCommunities, joinedCommunities) || other.joinedCommunities == joinedCommunities)&&(identical(other.userPosts, userPosts) || other.userPosts == userPosts)&&(identical(other.userBusinesses, userBusinesses) || other.userBusinesses == userBusinesses)&&(identical(other.userEvents, userEvents) || other.userEvents == userEvents)&&(identical(other.userJobs, userJobs) || other.userJobs == userJobs));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,joinedCommunities,userPosts,userBusinesses,userEvents,userJobs);
}

@override
String toString() {
    return 'UserActivityStatsDto(joinedCommunities: $joinedCommunities, userPosts: $userPosts, userBusinesses: $userBusinesses, userEvents: $userEvents, userJobs: $userJobs)';
}


}

/// @nodoc
abstract mixin class _$UserActivityStatsDtoCopyWith<$Res> implements $UserActivityStatsDtoCopyWith<$Res> {
  factory _$UserActivityStatsDtoCopyWith(_UserActivityStatsDto value, $Res Function(_UserActivityStatsDto) _then) = __$UserActivityStatsDtoCopyWithImpl;
@override @useResult
$Res call({
 int joinedCommunities, int userPosts, int userBusinesses, int userEvents, int userJobs
});




}
/// @nodoc
class __$UserActivityStatsDtoCopyWithImpl<$Res>
    implements _$UserActivityStatsDtoCopyWith<$Res> {
  __$UserActivityStatsDtoCopyWithImpl(this._self, this._then);

  final _UserActivityStatsDto _self;
  final $Res Function(_UserActivityStatsDto) _then;

/// Create a copy of UserActivityStatsDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? joinedCommunities = null,Object? userPosts = null,Object? userBusinesses = null,Object? userEvents = null,Object? userJobs = null,}) {
  return _then(_UserActivityStatsDto(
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
mixin _$JobDto {

 String get id; String get title; String? get companyName; String? get companyLogo; String? get workMode; num? get salaryMin; num? get salaryMax; String? get salaryCurrency; bool? get salaryHidden; String? get city; String? get country; String? get createdAt;
/// Create a copy of JobDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JobDtoCopyWith<JobDto> get copyWith => _$JobDtoCopyWithImpl<JobDto>(this as JobDto, _$identity);

  /// Serializes this JobDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as JobDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JobDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.companyName, _this.companyName) || other.companyName == _this.companyName)&&(identical(other.companyLogo, _this.companyLogo) || other.companyLogo == _this.companyLogo)&&(identical(other.workMode, _this.workMode) || other.workMode == _this.workMode)&&(identical(other.salaryMin, _this.salaryMin) || other.salaryMin == _this.salaryMin)&&(identical(other.salaryMax, _this.salaryMax) || other.salaryMax == _this.salaryMax)&&(identical(other.salaryCurrency, _this.salaryCurrency) || other.salaryCurrency == _this.salaryCurrency)&&(identical(other.salaryHidden, _this.salaryHidden) || other.salaryHidden == _this.salaryHidden)&&(identical(other.city, _this.city) || other.city == _this.city)&&(identical(other.country, _this.country) || other.country == _this.country)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as JobDto;
  return Object.hash(runtimeType,_this.id,_this.title,_this.companyName,_this.companyLogo,_this.workMode,_this.salaryMin,_this.salaryMax,_this.salaryCurrency,_this.salaryHidden,_this.city,_this.country,_this.createdAt);
}

@override
String toString() {
  final _this = this as JobDto;
  return 'JobDto(id: ${_this.id}, title: ${_this.title}, companyName: ${_this.companyName}, companyLogo: ${_this.companyLogo}, workMode: ${_this.workMode}, salaryMin: ${_this.salaryMin}, salaryMax: ${_this.salaryMax}, salaryCurrency: ${_this.salaryCurrency}, salaryHidden: ${_this.salaryHidden}, city: ${_this.city}, country: ${_this.country}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $JobDtoCopyWith<$Res>  {
  factory $JobDtoCopyWith(JobDto value, $Res Function(JobDto) _then) = _$JobDtoCopyWithImpl;
@useResult
$Res call({
 String id, String title, String? companyName, String? companyLogo, String? workMode, num? salaryMin, num? salaryMax, String? salaryCurrency, bool? salaryHidden, String? city, String? country, String? createdAt
});




}
/// @nodoc
class _$JobDtoCopyWithImpl<$Res>
    implements $JobDtoCopyWith<$Res> {
  _$JobDtoCopyWithImpl(this._self, this._then);

  final JobDto _self;
  final $Res Function(JobDto) _then;

/// Create a copy of JobDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? title = null,Object? companyName = freezed,Object? companyLogo = freezed,Object? workMode = freezed,Object? salaryMin = freezed,Object? salaryMax = freezed,Object? salaryCurrency = freezed,Object? salaryHidden = freezed,Object? city = freezed,Object? country = freezed,Object? createdAt = freezed,}) {
  return _then(JobDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,companyName: freezed == companyName ? _self.companyName : companyName // ignore: cast_nullable_to_non_nullable
as String?,companyLogo: freezed == companyLogo ? _self.companyLogo : companyLogo // ignore: cast_nullable_to_non_nullable
as String?,workMode: freezed == workMode ? _self.workMode : workMode // ignore: cast_nullable_to_non_nullable
as String?,salaryMin: freezed == salaryMin ? _self.salaryMin : salaryMin // ignore: cast_nullable_to_non_nullable
as num?,salaryMax: freezed == salaryMax ? _self.salaryMax : salaryMax // ignore: cast_nullable_to_non_nullable
as num?,salaryCurrency: freezed == salaryCurrency ? _self.salaryCurrency : salaryCurrency // ignore: cast_nullable_to_non_nullable
as String?,salaryHidden: freezed == salaryHidden ? _self.salaryHidden : salaryHidden // ignore: cast_nullable_to_non_nullable
as bool?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [JobDto].
extension JobDtoPatterns on JobDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _JobDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _JobDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _JobDto value)  $default,){
final _that = this;
switch (_that) {
case _JobDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _JobDto value)?  $default,){
final _that = this;
switch (_that) {
case _JobDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String title,  String? companyName,  String? companyLogo,  String? workMode,  num? salaryMin,  num? salaryMax,  String? salaryCurrency,  bool? salaryHidden,  String? city,  String? country,  String? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _JobDto() when $default != null:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String title,  String? companyName,  String? companyLogo,  String? workMode,  num? salaryMin,  num? salaryMax,  String? salaryCurrency,  bool? salaryHidden,  String? city,  String? country,  String? createdAt)  $default,) {final _that = this;
switch (_that) {
case _JobDto():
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String title,  String? companyName,  String? companyLogo,  String? workMode,  num? salaryMin,  num? salaryMax,  String? salaryCurrency,  bool? salaryHidden,  String? city,  String? country,  String? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _JobDto() when $default != null:
return $default(_that.id,_that.title,_that.companyName,_that.companyLogo,_that.workMode,_that.salaryMin,_that.salaryMax,_that.salaryCurrency,_that.salaryHidden,_that.city,_that.country,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _JobDto extends JobDto {
  const _JobDto({required this.id, this.title = '', this.companyName, this.companyLogo, this.workMode, this.salaryMin, this.salaryMax, this.salaryCurrency, this.salaryHidden, this.city, this.country, this.createdAt}): super._();
  factory _JobDto.fromJson(Map<String, dynamic> json) => _$JobDtoFromJson(json);

@override final  String id;
@override@JsonKey() final  String title;
@override final  String? companyName;
@override final  String? companyLogo;
@override final  String? workMode;
@override final  num? salaryMin;
@override final  num? salaryMax;
@override final  String? salaryCurrency;
@override final  bool? salaryHidden;
@override final  String? city;
@override final  String? country;
@override final  String? createdAt;

/// Create a copy of JobDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$JobDtoCopyWith<_JobDto> get copyWith => __$JobDtoCopyWithImpl<_JobDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$JobDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _JobDto&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&(identical(other.companyName, companyName) || other.companyName == companyName)&&(identical(other.companyLogo, companyLogo) || other.companyLogo == companyLogo)&&(identical(other.workMode, workMode) || other.workMode == workMode)&&(identical(other.salaryMin, salaryMin) || other.salaryMin == salaryMin)&&(identical(other.salaryMax, salaryMax) || other.salaryMax == salaryMax)&&(identical(other.salaryCurrency, salaryCurrency) || other.salaryCurrency == salaryCurrency)&&(identical(other.salaryHidden, salaryHidden) || other.salaryHidden == salaryHidden)&&(identical(other.city, city) || other.city == city)&&(identical(other.country, country) || other.country == country)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,title,companyName,companyLogo,workMode,salaryMin,salaryMax,salaryCurrency,salaryHidden,city,country,createdAt);
}

@override
String toString() {
    return 'JobDto(id: $id, title: $title, companyName: $companyName, companyLogo: $companyLogo, workMode: $workMode, salaryMin: $salaryMin, salaryMax: $salaryMax, salaryCurrency: $salaryCurrency, salaryHidden: $salaryHidden, city: $city, country: $country, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$JobDtoCopyWith<$Res> implements $JobDtoCopyWith<$Res> {
  factory _$JobDtoCopyWith(_JobDto value, $Res Function(_JobDto) _then) = __$JobDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String title, String? companyName, String? companyLogo, String? workMode, num? salaryMin, num? salaryMax, String? salaryCurrency, bool? salaryHidden, String? city, String? country, String? createdAt
});




}
/// @nodoc
class __$JobDtoCopyWithImpl<$Res>
    implements _$JobDtoCopyWith<$Res> {
  __$JobDtoCopyWithImpl(this._self, this._then);

  final _JobDto _self;
  final $Res Function(_JobDto) _then;

/// Create a copy of JobDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? title = null,Object? companyName = freezed,Object? companyLogo = freezed,Object? workMode = freezed,Object? salaryMin = freezed,Object? salaryMax = freezed,Object? salaryCurrency = freezed,Object? salaryHidden = freezed,Object? city = freezed,Object? country = freezed,Object? createdAt = freezed,}) {
  return _then(_JobDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,companyName: freezed == companyName ? _self.companyName : companyName // ignore: cast_nullable_to_non_nullable
as String?,companyLogo: freezed == companyLogo ? _self.companyLogo : companyLogo // ignore: cast_nullable_to_non_nullable
as String?,workMode: freezed == workMode ? _self.workMode : workMode // ignore: cast_nullable_to_non_nullable
as String?,salaryMin: freezed == salaryMin ? _self.salaryMin : salaryMin // ignore: cast_nullable_to_non_nullable
as num?,salaryMax: freezed == salaryMax ? _self.salaryMax : salaryMax // ignore: cast_nullable_to_non_nullable
as num?,salaryCurrency: freezed == salaryCurrency ? _self.salaryCurrency : salaryCurrency // ignore: cast_nullable_to_non_nullable
as String?,salaryHidden: freezed == salaryHidden ? _self.salaryHidden : salaryHidden // ignore: cast_nullable_to_non_nullable
as bool?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$CommunitySuggestionDto {

 String get id; String get name; String? get image;@JsonKey(name: 'category_name') String? get categoryName;@JsonKey(name: '_count') CommunityCountDto? get count;
/// Create a copy of CommunitySuggestionDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunitySuggestionDtoCopyWith<CommunitySuggestionDto> get copyWith => _$CommunitySuggestionDtoCopyWithImpl<CommunitySuggestionDto>(this as CommunitySuggestionDto, _$identity);

  /// Serializes this CommunitySuggestionDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CommunitySuggestionDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunitySuggestionDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.image, _this.image) || other.image == _this.image)&&(identical(other.categoryName, _this.categoryName) || other.categoryName == _this.categoryName)&&(identical(other.count, _this.count) || other.count == _this.count));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CommunitySuggestionDto;
  return Object.hash(runtimeType,_this.id,_this.name,_this.image,_this.categoryName,_this.count);
}

@override
String toString() {
  final _this = this as CommunitySuggestionDto;
  return 'CommunitySuggestionDto(id: ${_this.id}, name: ${_this.name}, image: ${_this.image}, categoryName: ${_this.categoryName}, count: ${_this.count})';
}


}

/// @nodoc
abstract mixin class $CommunitySuggestionDtoCopyWith<$Res>  {
  factory $CommunitySuggestionDtoCopyWith(CommunitySuggestionDto value, $Res Function(CommunitySuggestionDto) _then) = _$CommunitySuggestionDtoCopyWithImpl;
@useResult
$Res call({
 String id, String name, String? image,@JsonKey(name: 'category_name') String? categoryName,@JsonKey(name: '_count') CommunityCountDto? count
});


$CommunityCountDtoCopyWith<$Res>? get count;

}
/// @nodoc
class _$CommunitySuggestionDtoCopyWithImpl<$Res>
    implements $CommunitySuggestionDtoCopyWith<$Res> {
  _$CommunitySuggestionDtoCopyWithImpl(this._self, this._then);

  final CommunitySuggestionDto _self;
  final $Res Function(CommunitySuggestionDto) _then;

/// Create a copy of CommunitySuggestionDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? image = freezed,Object? categoryName = freezed,Object? count = freezed,}) {
  return _then(CommunitySuggestionDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,image: freezed == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String?,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,count: freezed == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as CommunityCountDto?,
  ));
}
/// Create a copy of CommunitySuggestionDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CommunityCountDtoCopyWith<$Res>? get count {
    if (_self.count == null) {
    return null;
  }

  return $CommunityCountDtoCopyWith<$Res>(_self.count!, (value) {
    return _then(_self.copyWith(count: value));
  });
}
}


/// Adds pattern-matching-related methods to [CommunitySuggestionDto].
extension CommunitySuggestionDtoPatterns on CommunitySuggestionDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunitySuggestionDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunitySuggestionDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunitySuggestionDto value)  $default,){
final _that = this;
switch (_that) {
case _CommunitySuggestionDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunitySuggestionDto value)?  $default,){
final _that = this;
switch (_that) {
case _CommunitySuggestionDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String? image, @JsonKey(name: 'category_name')  String? categoryName, @JsonKey(name: '_count')  CommunityCountDto? count)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunitySuggestionDto() when $default != null:
return $default(_that.id,_that.name,_that.image,_that.categoryName,_that.count);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String? image, @JsonKey(name: 'category_name')  String? categoryName, @JsonKey(name: '_count')  CommunityCountDto? count)  $default,) {final _that = this;
switch (_that) {
case _CommunitySuggestionDto():
return $default(_that.id,_that.name,_that.image,_that.categoryName,_that.count);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String? image, @JsonKey(name: 'category_name')  String? categoryName, @JsonKey(name: '_count')  CommunityCountDto? count)?  $default,) {final _that = this;
switch (_that) {
case _CommunitySuggestionDto() when $default != null:
return $default(_that.id,_that.name,_that.image,_that.categoryName,_that.count);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunitySuggestionDto extends CommunitySuggestionDto {
  const _CommunitySuggestionDto({required this.id, this.name = '', this.image, @JsonKey(name: 'category_name') this.categoryName, @JsonKey(name: '_count') this.count}): super._();
  factory _CommunitySuggestionDto.fromJson(Map<String, dynamic> json) => _$CommunitySuggestionDtoFromJson(json);

@override final  String id;
@override@JsonKey() final  String name;
@override final  String? image;
@override@JsonKey(name: 'category_name') final  String? categoryName;
@override@JsonKey(name: '_count') final  CommunityCountDto? count;

/// Create a copy of CommunitySuggestionDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunitySuggestionDtoCopyWith<_CommunitySuggestionDto> get copyWith => __$CommunitySuggestionDtoCopyWithImpl<_CommunitySuggestionDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunitySuggestionDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunitySuggestionDto&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.image, image) || other.image == image)&&(identical(other.categoryName, categoryName) || other.categoryName == categoryName)&&(identical(other.count, count) || other.count == count));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,image,categoryName,count);
}

@override
String toString() {
    return 'CommunitySuggestionDto(id: $id, name: $name, image: $image, categoryName: $categoryName, count: $count)';
}


}

/// @nodoc
abstract mixin class _$CommunitySuggestionDtoCopyWith<$Res> implements $CommunitySuggestionDtoCopyWith<$Res> {
  factory _$CommunitySuggestionDtoCopyWith(_CommunitySuggestionDto value, $Res Function(_CommunitySuggestionDto) _then) = __$CommunitySuggestionDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String? image,@JsonKey(name: 'category_name') String? categoryName,@JsonKey(name: '_count') CommunityCountDto? count
});


@override $CommunityCountDtoCopyWith<$Res>? get count;

}
/// @nodoc
class __$CommunitySuggestionDtoCopyWithImpl<$Res>
    implements _$CommunitySuggestionDtoCopyWith<$Res> {
  __$CommunitySuggestionDtoCopyWithImpl(this._self, this._then);

  final _CommunitySuggestionDto _self;
  final $Res Function(_CommunitySuggestionDto) _then;

/// Create a copy of CommunitySuggestionDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? image = freezed,Object? categoryName = freezed,Object? count = freezed,}) {
  return _then(_CommunitySuggestionDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,image: freezed == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String?,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,count: freezed == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as CommunityCountDto?,
  ));
}

/// Create a copy of CommunitySuggestionDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CommunityCountDtoCopyWith<$Res>? get count {
    if (_self.count == null) {
    return null;
  }

  return $CommunityCountDtoCopyWith<$Res>(_self.count!, (value) {
    return _then(_self.copyWith(count: value));
  });
}
}


/// @nodoc
mixin _$CommunityCountDto {

 int get members; int get posts;
/// Create a copy of CommunityCountDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityCountDtoCopyWith<CommunityCountDto> get copyWith => _$CommunityCountDtoCopyWithImpl<CommunityCountDto>(this as CommunityCountDto, _$identity);

  /// Serializes this CommunityCountDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CommunityCountDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityCountDto&&(identical(other.members, _this.members) || other.members == _this.members)&&(identical(other.posts, _this.posts) || other.posts == _this.posts));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CommunityCountDto;
  return Object.hash(runtimeType,_this.members,_this.posts);
}

@override
String toString() {
  final _this = this as CommunityCountDto;
  return 'CommunityCountDto(members: ${_this.members}, posts: ${_this.posts})';
}


}

/// @nodoc
abstract mixin class $CommunityCountDtoCopyWith<$Res>  {
  factory $CommunityCountDtoCopyWith(CommunityCountDto value, $Res Function(CommunityCountDto) _then) = _$CommunityCountDtoCopyWithImpl;
@useResult
$Res call({
 int members, int posts
});




}
/// @nodoc
class _$CommunityCountDtoCopyWithImpl<$Res>
    implements $CommunityCountDtoCopyWith<$Res> {
  _$CommunityCountDtoCopyWithImpl(this._self, this._then);

  final CommunityCountDto _self;
  final $Res Function(CommunityCountDto) _then;

/// Create a copy of CommunityCountDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? members = null,Object? posts = null,}) {
  return _then(CommunityCountDto(
members: null == members ? _self.members : members // ignore: cast_nullable_to_non_nullable
as int,posts: null == posts ? _self.posts : posts // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [CommunityCountDto].
extension CommunityCountDtoPatterns on CommunityCountDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityCountDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityCountDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityCountDto value)  $default,){
final _that = this;
switch (_that) {
case _CommunityCountDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityCountDto value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityCountDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int members,  int posts)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunityCountDto() when $default != null:
return $default(_that.members,_that.posts);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int members,  int posts)  $default,) {final _that = this;
switch (_that) {
case _CommunityCountDto():
return $default(_that.members,_that.posts);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int members,  int posts)?  $default,) {final _that = this;
switch (_that) {
case _CommunityCountDto() when $default != null:
return $default(_that.members,_that.posts);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunityCountDto implements CommunityCountDto {
  const _CommunityCountDto({this.members = 0, this.posts = 0});
  factory _CommunityCountDto.fromJson(Map<String, dynamic> json) => _$CommunityCountDtoFromJson(json);

@override@JsonKey() final  int members;
@override@JsonKey() final  int posts;

/// Create a copy of CommunityCountDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityCountDtoCopyWith<_CommunityCountDto> get copyWith => __$CommunityCountDtoCopyWithImpl<_CommunityCountDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunityCountDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityCountDto&&(identical(other.members, members) || other.members == members)&&(identical(other.posts, posts) || other.posts == posts));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,members,posts);
}

@override
String toString() {
    return 'CommunityCountDto(members: $members, posts: $posts)';
}


}

/// @nodoc
abstract mixin class _$CommunityCountDtoCopyWith<$Res> implements $CommunityCountDtoCopyWith<$Res> {
  factory _$CommunityCountDtoCopyWith(_CommunityCountDto value, $Res Function(_CommunityCountDto) _then) = __$CommunityCountDtoCopyWithImpl;
@override @useResult
$Res call({
 int members, int posts
});




}
/// @nodoc
class __$CommunityCountDtoCopyWithImpl<$Res>
    implements _$CommunityCountDtoCopyWith<$Res> {
  __$CommunityCountDtoCopyWithImpl(this._self, this._then);

  final _CommunityCountDto _self;
  final $Res Function(_CommunityCountDto) _then;

/// Create a copy of CommunityCountDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? members = null,Object? posts = null,}) {
  return _then(_CommunityCountDto(
members: null == members ? _self.members : members // ignore: cast_nullable_to_non_nullable
as int,posts: null == posts ? _self.posts : posts // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$EventDto {

 String get id; String get title; String? get eventDate; String? get eventTime; String? get eventCategory; String? get eventMode; String? get location; String? get address; List<String> get images;
/// Create a copy of EventDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EventDtoCopyWith<EventDto> get copyWith => _$EventDtoCopyWithImpl<EventDto>(this as EventDto, _$identity);

  /// Serializes this EventDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as EventDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EventDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.eventDate, _this.eventDate) || other.eventDate == _this.eventDate)&&(identical(other.eventTime, _this.eventTime) || other.eventTime == _this.eventTime)&&(identical(other.eventCategory, _this.eventCategory) || other.eventCategory == _this.eventCategory)&&(identical(other.eventMode, _this.eventMode) || other.eventMode == _this.eventMode)&&(identical(other.location, _this.location) || other.location == _this.location)&&(identical(other.address, _this.address) || other.address == _this.address)&&const DeepCollectionEquality().equals(other.images, _this.images));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as EventDto;
  return Object.hash(runtimeType,_this.id,_this.title,_this.eventDate,_this.eventTime,_this.eventCategory,_this.eventMode,_this.location,_this.address,const DeepCollectionEquality().hash(_this.images));
}

@override
String toString() {
  final _this = this as EventDto;
  return 'EventDto(id: ${_this.id}, title: ${_this.title}, eventDate: ${_this.eventDate}, eventTime: ${_this.eventTime}, eventCategory: ${_this.eventCategory}, eventMode: ${_this.eventMode}, location: ${_this.location}, address: ${_this.address}, images: ${_this.images})';
}


}

/// @nodoc
abstract mixin class $EventDtoCopyWith<$Res>  {
  factory $EventDtoCopyWith(EventDto value, $Res Function(EventDto) _then) = _$EventDtoCopyWithImpl;
@useResult
$Res call({
 String id, String title, String? eventDate, String? eventTime, String? eventCategory, String? eventMode, String? location, String? address, List<String> images
});




}
/// @nodoc
class _$EventDtoCopyWithImpl<$Res>
    implements $EventDtoCopyWith<$Res> {
  _$EventDtoCopyWithImpl(this._self, this._then);

  final EventDto _self;
  final $Res Function(EventDto) _then;

/// Create a copy of EventDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? title = null,Object? eventDate = freezed,Object? eventTime = freezed,Object? eventCategory = freezed,Object? eventMode = freezed,Object? location = freezed,Object? address = freezed,Object? images = null,}) {
  return _then(EventDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,eventDate: freezed == eventDate ? _self.eventDate : eventDate // ignore: cast_nullable_to_non_nullable
as String?,eventTime: freezed == eventTime ? _self.eventTime : eventTime // ignore: cast_nullable_to_non_nullable
as String?,eventCategory: freezed == eventCategory ? _self.eventCategory : eventCategory // ignore: cast_nullable_to_non_nullable
as String?,eventMode: freezed == eventMode ? _self.eventMode : eventMode // ignore: cast_nullable_to_non_nullable
as String?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,address: freezed == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String?,images: null == images ? _self.images : images // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [EventDto].
extension EventDtoPatterns on EventDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _EventDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _EventDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _EventDto value)  $default,){
final _that = this;
switch (_that) {
case _EventDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _EventDto value)?  $default,){
final _that = this;
switch (_that) {
case _EventDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String title,  String? eventDate,  String? eventTime,  String? eventCategory,  String? eventMode,  String? location,  String? address,  List<String> images)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _EventDto() when $default != null:
return $default(_that.id,_that.title,_that.eventDate,_that.eventTime,_that.eventCategory,_that.eventMode,_that.location,_that.address,_that.images);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String title,  String? eventDate,  String? eventTime,  String? eventCategory,  String? eventMode,  String? location,  String? address,  List<String> images)  $default,) {final _that = this;
switch (_that) {
case _EventDto():
return $default(_that.id,_that.title,_that.eventDate,_that.eventTime,_that.eventCategory,_that.eventMode,_that.location,_that.address,_that.images);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String title,  String? eventDate,  String? eventTime,  String? eventCategory,  String? eventMode,  String? location,  String? address,  List<String> images)?  $default,) {final _that = this;
switch (_that) {
case _EventDto() when $default != null:
return $default(_that.id,_that.title,_that.eventDate,_that.eventTime,_that.eventCategory,_that.eventMode,_that.location,_that.address,_that.images);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _EventDto extends EventDto {
  const _EventDto({required this.id, this.title = '', this.eventDate, this.eventTime, this.eventCategory, this.eventMode, this.location, this.address,  List<String> images = const []}): _images = images,super._();
  factory _EventDto.fromJson(Map<String, dynamic> json) => _$EventDtoFromJson(json);

@override final  String id;
@override@JsonKey() final  String title;
@override final  String? eventDate;
@override final  String? eventTime;
@override final  String? eventCategory;
@override final  String? eventMode;
@override final  String? location;
@override final  String? address;
 final  List<String> _images;
@override@JsonKey() List<String> get images {
  if (_images is EqualUnmodifiableListView) return _images;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_images);
}


/// Create a copy of EventDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$EventDtoCopyWith<_EventDto> get copyWith => __$EventDtoCopyWithImpl<_EventDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$EventDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _EventDto&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&(identical(other.eventDate, eventDate) || other.eventDate == eventDate)&&(identical(other.eventTime, eventTime) || other.eventTime == eventTime)&&(identical(other.eventCategory, eventCategory) || other.eventCategory == eventCategory)&&(identical(other.eventMode, eventMode) || other.eventMode == eventMode)&&(identical(other.location, location) || other.location == location)&&(identical(other.address, address) || other.address == address)&&const DeepCollectionEquality().equals(other.images, _images));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,title,eventDate,eventTime,eventCategory,eventMode,location,address,const DeepCollectionEquality().hash(_images));
}

@override
String toString() {
    return 'EventDto(id: $id, title: $title, eventDate: $eventDate, eventTime: $eventTime, eventCategory: $eventCategory, eventMode: $eventMode, location: $location, address: $address, images: $images)';
}


}

/// @nodoc
abstract mixin class _$EventDtoCopyWith<$Res> implements $EventDtoCopyWith<$Res> {
  factory _$EventDtoCopyWith(_EventDto value, $Res Function(_EventDto) _then) = __$EventDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String title, String? eventDate, String? eventTime, String? eventCategory, String? eventMode, String? location, String? address, List<String> images
});




}
/// @nodoc
class __$EventDtoCopyWithImpl<$Res>
    implements _$EventDtoCopyWith<$Res> {
  __$EventDtoCopyWithImpl(this._self, this._then);

  final _EventDto _self;
  final $Res Function(_EventDto) _then;

/// Create a copy of EventDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? title = null,Object? eventDate = freezed,Object? eventTime = freezed,Object? eventCategory = freezed,Object? eventMode = freezed,Object? location = freezed,Object? address = freezed,Object? images = null,}) {
  return _then(_EventDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,eventDate: freezed == eventDate ? _self.eventDate : eventDate // ignore: cast_nullable_to_non_nullable
as String?,eventTime: freezed == eventTime ? _self.eventTime : eventTime // ignore: cast_nullable_to_non_nullable
as String?,eventCategory: freezed == eventCategory ? _self.eventCategory : eventCategory // ignore: cast_nullable_to_non_nullable
as String?,eventMode: freezed == eventMode ? _self.eventMode : eventMode // ignore: cast_nullable_to_non_nullable
as String?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,address: freezed == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String?,images: null == images ? _self._images : images // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$BusinessDto {

 String get id; String get name; String? get logo; String? get city; String? get cityName; BusinessCategoryDto? get category;
/// Create a copy of BusinessDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BusinessDtoCopyWith<BusinessDto> get copyWith => _$BusinessDtoCopyWithImpl<BusinessDto>(this as BusinessDto, _$identity);

  /// Serializes this BusinessDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BusinessDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BusinessDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.logo, _this.logo) || other.logo == _this.logo)&&(identical(other.city, _this.city) || other.city == _this.city)&&(identical(other.cityName, _this.cityName) || other.cityName == _this.cityName)&&(identical(other.category, _this.category) || other.category == _this.category));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BusinessDto;
  return Object.hash(runtimeType,_this.id,_this.name,_this.logo,_this.city,_this.cityName,_this.category);
}

@override
String toString() {
  final _this = this as BusinessDto;
  return 'BusinessDto(id: ${_this.id}, name: ${_this.name}, logo: ${_this.logo}, city: ${_this.city}, cityName: ${_this.cityName}, category: ${_this.category})';
}


}

/// @nodoc
abstract mixin class $BusinessDtoCopyWith<$Res>  {
  factory $BusinessDtoCopyWith(BusinessDto value, $Res Function(BusinessDto) _then) = _$BusinessDtoCopyWithImpl;
@useResult
$Res call({
 String id, String name, String? logo, String? city, String? cityName, BusinessCategoryDto? category
});


$BusinessCategoryDtoCopyWith<$Res>? get category;

}
/// @nodoc
class _$BusinessDtoCopyWithImpl<$Res>
    implements $BusinessDtoCopyWith<$Res> {
  _$BusinessDtoCopyWithImpl(this._self, this._then);

  final BusinessDto _self;
  final $Res Function(BusinessDto) _then;

/// Create a copy of BusinessDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? logo = freezed,Object? city = freezed,Object? cityName = freezed,Object? category = freezed,}) {
  return _then(BusinessDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,logo: freezed == logo ? _self.logo : logo // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,cityName: freezed == cityName ? _self.cityName : cityName // ignore: cast_nullable_to_non_nullable
as String?,category: freezed == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as BusinessCategoryDto?,
  ));
}
/// Create a copy of BusinessDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BusinessCategoryDtoCopyWith<$Res>? get category {
    if (_self.category == null) {
    return null;
  }

  return $BusinessCategoryDtoCopyWith<$Res>(_self.category!, (value) {
    return _then(_self.copyWith(category: value));
  });
}
}


/// Adds pattern-matching-related methods to [BusinessDto].
extension BusinessDtoPatterns on BusinessDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BusinessDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BusinessDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BusinessDto value)  $default,){
final _that = this;
switch (_that) {
case _BusinessDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BusinessDto value)?  $default,){
final _that = this;
switch (_that) {
case _BusinessDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String? logo,  String? city,  String? cityName,  BusinessCategoryDto? category)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BusinessDto() when $default != null:
return $default(_that.id,_that.name,_that.logo,_that.city,_that.cityName,_that.category);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String? logo,  String? city,  String? cityName,  BusinessCategoryDto? category)  $default,) {final _that = this;
switch (_that) {
case _BusinessDto():
return $default(_that.id,_that.name,_that.logo,_that.city,_that.cityName,_that.category);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String? logo,  String? city,  String? cityName,  BusinessCategoryDto? category)?  $default,) {final _that = this;
switch (_that) {
case _BusinessDto() when $default != null:
return $default(_that.id,_that.name,_that.logo,_that.city,_that.cityName,_that.category);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BusinessDto extends BusinessDto {
  const _BusinessDto({required this.id, this.name = '', this.logo, this.city, this.cityName, this.category}): super._();
  factory _BusinessDto.fromJson(Map<String, dynamic> json) => _$BusinessDtoFromJson(json);

@override final  String id;
@override@JsonKey() final  String name;
@override final  String? logo;
@override final  String? city;
@override final  String? cityName;
@override final  BusinessCategoryDto? category;

/// Create a copy of BusinessDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BusinessDtoCopyWith<_BusinessDto> get copyWith => __$BusinessDtoCopyWithImpl<_BusinessDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BusinessDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BusinessDto&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.logo, logo) || other.logo == logo)&&(identical(other.city, city) || other.city == city)&&(identical(other.cityName, cityName) || other.cityName == cityName)&&(identical(other.category, category) || other.category == category));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,logo,city,cityName,category);
}

@override
String toString() {
    return 'BusinessDto(id: $id, name: $name, logo: $logo, city: $city, cityName: $cityName, category: $category)';
}


}

/// @nodoc
abstract mixin class _$BusinessDtoCopyWith<$Res> implements $BusinessDtoCopyWith<$Res> {
  factory _$BusinessDtoCopyWith(_BusinessDto value, $Res Function(_BusinessDto) _then) = __$BusinessDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String? logo, String? city, String? cityName, BusinessCategoryDto? category
});


@override $BusinessCategoryDtoCopyWith<$Res>? get category;

}
/// @nodoc
class __$BusinessDtoCopyWithImpl<$Res>
    implements _$BusinessDtoCopyWith<$Res> {
  __$BusinessDtoCopyWithImpl(this._self, this._then);

  final _BusinessDto _self;
  final $Res Function(_BusinessDto) _then;

/// Create a copy of BusinessDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? logo = freezed,Object? city = freezed,Object? cityName = freezed,Object? category = freezed,}) {
  return _then(_BusinessDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,logo: freezed == logo ? _self.logo : logo // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,cityName: freezed == cityName ? _self.cityName : cityName // ignore: cast_nullable_to_non_nullable
as String?,category: freezed == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as BusinessCategoryDto?,
  ));
}

/// Create a copy of BusinessDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BusinessCategoryDtoCopyWith<$Res>? get category {
    if (_self.category == null) {
    return null;
  }

  return $BusinessCategoryDtoCopyWith<$Res>(_self.category!, (value) {
    return _then(_self.copyWith(category: value));
  });
}
}


/// @nodoc
mixin _$BusinessCategoryDto {

 String? get name;
/// Create a copy of BusinessCategoryDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BusinessCategoryDtoCopyWith<BusinessCategoryDto> get copyWith => _$BusinessCategoryDtoCopyWithImpl<BusinessCategoryDto>(this as BusinessCategoryDto, _$identity);

  /// Serializes this BusinessCategoryDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BusinessCategoryDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BusinessCategoryDto&&(identical(other.name, _this.name) || other.name == _this.name));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BusinessCategoryDto;
  return Object.hash(runtimeType,_this.name);
}

@override
String toString() {
  final _this = this as BusinessCategoryDto;
  return 'BusinessCategoryDto(name: ${_this.name})';
}


}

/// @nodoc
abstract mixin class $BusinessCategoryDtoCopyWith<$Res>  {
  factory $BusinessCategoryDtoCopyWith(BusinessCategoryDto value, $Res Function(BusinessCategoryDto) _then) = _$BusinessCategoryDtoCopyWithImpl;
@useResult
$Res call({
 String? name
});




}
/// @nodoc
class _$BusinessCategoryDtoCopyWithImpl<$Res>
    implements $BusinessCategoryDtoCopyWith<$Res> {
  _$BusinessCategoryDtoCopyWithImpl(this._self, this._then);

  final BusinessCategoryDto _self;
  final $Res Function(BusinessCategoryDto) _then;

/// Create a copy of BusinessCategoryDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = freezed,}) {
  return _then(BusinessCategoryDto(
name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [BusinessCategoryDto].
extension BusinessCategoryDtoPatterns on BusinessCategoryDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BusinessCategoryDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BusinessCategoryDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BusinessCategoryDto value)  $default,){
final _that = this;
switch (_that) {
case _BusinessCategoryDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BusinessCategoryDto value)?  $default,){
final _that = this;
switch (_that) {
case _BusinessCategoryDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? name)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BusinessCategoryDto() when $default != null:
return $default(_that.name);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? name)  $default,) {final _that = this;
switch (_that) {
case _BusinessCategoryDto():
return $default(_that.name);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? name)?  $default,) {final _that = this;
switch (_that) {
case _BusinessCategoryDto() when $default != null:
return $default(_that.name);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BusinessCategoryDto implements BusinessCategoryDto {
  const _BusinessCategoryDto({this.name});
  factory _BusinessCategoryDto.fromJson(Map<String, dynamic> json) => _$BusinessCategoryDtoFromJson(json);

@override final  String? name;

/// Create a copy of BusinessCategoryDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BusinessCategoryDtoCopyWith<_BusinessCategoryDto> get copyWith => __$BusinessCategoryDtoCopyWithImpl<_BusinessCategoryDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BusinessCategoryDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BusinessCategoryDto&&(identical(other.name, name) || other.name == name));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'BusinessCategoryDto(name: $name)';
}


}

/// @nodoc
abstract mixin class _$BusinessCategoryDtoCopyWith<$Res> implements $BusinessCategoryDtoCopyWith<$Res> {
  factory _$BusinessCategoryDtoCopyWith(_BusinessCategoryDto value, $Res Function(_BusinessCategoryDto) _then) = __$BusinessCategoryDtoCopyWithImpl;
@override @useResult
$Res call({
 String? name
});




}
/// @nodoc
class __$BusinessCategoryDtoCopyWithImpl<$Res>
    implements _$BusinessCategoryDtoCopyWith<$Res> {
  __$BusinessCategoryDtoCopyWithImpl(this._self, this._then);

  final _BusinessCategoryDto _self;
  final $Res Function(_BusinessCategoryDto) _then;

/// Create a copy of BusinessCategoryDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = freezed,}) {
  return _then(_BusinessCategoryDto(
name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
