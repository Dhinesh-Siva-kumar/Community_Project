// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'community_dtos.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CommunityDto {

 String get id; String get name; String? get description; String? get image; String? get location; String? get country;@JsonKey(name: 'country_id') int? get countryId;@JsonKey(name: 'interest_ids') List<int>? get interestIds;@JsonKey(name: 'category_name') String? get categoryName;@JsonKey(name: '_count') CommunityCountsDto? get count;@JsonKey(name: 'is_joined') bool get isJoined;@JsonKey(name: 'is_private') bool get isPrivate;@JsonKey(name: 'is_global') bool get isGlobal;@JsonKey(name: 'community_type') String? get communityType;@JsonKey(name: 'is_default') bool get isDefault;@JsonKey(name: 'is_readonly') bool get isReadonly;@JsonKey(name: 'is_active') bool get isActive;@JsonKey(name: 'community_modes') List<String>? get modes; List<String>? get rules;@JsonKey(name: 'created_by_id') String? get createdById; CreatorDto? get createdBy; String? get createdAt;@JsonKey(name: 'created_at') String? get createdAtRaw; String? get status;@JsonKey(name: 'rejection_reason') String? get rejectionReason;
/// Create a copy of CommunityDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityDtoCopyWith<CommunityDto> get copyWith => _$CommunityDtoCopyWithImpl<CommunityDto>(this as CommunityDto, _$identity);

  /// Serializes this CommunityDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CommunityDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.description, _this.description) || other.description == _this.description)&&(identical(other.image, _this.image) || other.image == _this.image)&&(identical(other.location, _this.location) || other.location == _this.location)&&(identical(other.country, _this.country) || other.country == _this.country)&&(identical(other.countryId, _this.countryId) || other.countryId == _this.countryId)&&const DeepCollectionEquality().equals(other.interestIds, _this.interestIds)&&(identical(other.categoryName, _this.categoryName) || other.categoryName == _this.categoryName)&&(identical(other.count, _this.count) || other.count == _this.count)&&(identical(other.isJoined, _this.isJoined) || other.isJoined == _this.isJoined)&&(identical(other.isPrivate, _this.isPrivate) || other.isPrivate == _this.isPrivate)&&(identical(other.isGlobal, _this.isGlobal) || other.isGlobal == _this.isGlobal)&&(identical(other.communityType, _this.communityType) || other.communityType == _this.communityType)&&(identical(other.isDefault, _this.isDefault) || other.isDefault == _this.isDefault)&&(identical(other.isReadonly, _this.isReadonly) || other.isReadonly == _this.isReadonly)&&(identical(other.isActive, _this.isActive) || other.isActive == _this.isActive)&&const DeepCollectionEquality().equals(other.modes, _this.modes)&&const DeepCollectionEquality().equals(other.rules, _this.rules)&&(identical(other.createdById, _this.createdById) || other.createdById == _this.createdById)&&(identical(other.createdBy, _this.createdBy) || other.createdBy == _this.createdBy)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.createdAtRaw, _this.createdAtRaw) || other.createdAtRaw == _this.createdAtRaw)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.rejectionReason, _this.rejectionReason) || other.rejectionReason == _this.rejectionReason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CommunityDto;
  return Object.hashAll([runtimeType,_this.id,_this.name,_this.description,_this.image,_this.location,_this.country,_this.countryId,const DeepCollectionEquality().hash(_this.interestIds),_this.categoryName,_this.count,_this.isJoined,_this.isPrivate,_this.isGlobal,_this.communityType,_this.isDefault,_this.isReadonly,_this.isActive,const DeepCollectionEquality().hash(_this.modes),const DeepCollectionEquality().hash(_this.rules),_this.createdById,_this.createdBy,_this.createdAt,_this.createdAtRaw,_this.status,_this.rejectionReason]);
}

@override
String toString() {
  final _this = this as CommunityDto;
  return 'CommunityDto(id: ${_this.id}, name: ${_this.name}, description: ${_this.description}, image: ${_this.image}, location: ${_this.location}, country: ${_this.country}, countryId: ${_this.countryId}, interestIds: ${_this.interestIds}, categoryName: ${_this.categoryName}, count: ${_this.count}, isJoined: ${_this.isJoined}, isPrivate: ${_this.isPrivate}, isGlobal: ${_this.isGlobal}, communityType: ${_this.communityType}, isDefault: ${_this.isDefault}, isReadonly: ${_this.isReadonly}, isActive: ${_this.isActive}, modes: ${_this.modes}, rules: ${_this.rules}, createdById: ${_this.createdById}, createdBy: ${_this.createdBy}, createdAt: ${_this.createdAt}, createdAtRaw: ${_this.createdAtRaw}, status: ${_this.status}, rejectionReason: ${_this.rejectionReason})';
}


}

/// @nodoc
abstract mixin class $CommunityDtoCopyWith<$Res>  {
  factory $CommunityDtoCopyWith(CommunityDto value, $Res Function(CommunityDto) _then) = _$CommunityDtoCopyWithImpl;
@useResult
$Res call({
 String id, String name, String? description, String? image, String? location, String? country,@JsonKey(name: 'country_id') int? countryId,@JsonKey(name: 'interest_ids') List<int>? interestIds,@JsonKey(name: 'category_name') String? categoryName,@JsonKey(name: '_count') CommunityCountsDto? count,@JsonKey(name: 'is_joined') bool isJoined,@JsonKey(name: 'is_private') bool isPrivate,@JsonKey(name: 'is_global') bool isGlobal,@JsonKey(name: 'community_type') String? communityType,@JsonKey(name: 'is_default') bool isDefault,@JsonKey(name: 'is_readonly') bool isReadonly,@JsonKey(name: 'is_active') bool isActive,@JsonKey(name: 'community_modes') List<String>? modes, List<String>? rules,@JsonKey(name: 'created_by_id') String? createdById, CreatorDto? createdBy, String? createdAt,@JsonKey(name: 'created_at') String? createdAtRaw, String? status,@JsonKey(name: 'rejection_reason') String? rejectionReason
});


$CommunityCountsDtoCopyWith<$Res>? get count;$CreatorDtoCopyWith<$Res>? get createdBy;

}
/// @nodoc
class _$CommunityDtoCopyWithImpl<$Res>
    implements $CommunityDtoCopyWith<$Res> {
  _$CommunityDtoCopyWithImpl(this._self, this._then);

  final CommunityDto _self;
  final $Res Function(CommunityDto) _then;

/// Create a copy of CommunityDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? description = freezed,Object? image = freezed,Object? location = freezed,Object? country = freezed,Object? countryId = freezed,Object? interestIds = freezed,Object? categoryName = freezed,Object? count = freezed,Object? isJoined = null,Object? isPrivate = null,Object? isGlobal = null,Object? communityType = freezed,Object? isDefault = null,Object? isReadonly = null,Object? isActive = null,Object? modes = freezed,Object? rules = freezed,Object? createdById = freezed,Object? createdBy = freezed,Object? createdAt = freezed,Object? createdAtRaw = freezed,Object? status = freezed,Object? rejectionReason = freezed,}) {
  return _then(CommunityDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,image: freezed == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,countryId: freezed == countryId ? _self.countryId : countryId // ignore: cast_nullable_to_non_nullable
as int?,interestIds: freezed == interestIds ? _self.interestIds : interestIds // ignore: cast_nullable_to_non_nullable
as List<int>?,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,count: freezed == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as CommunityCountsDto?,isJoined: null == isJoined ? _self.isJoined : isJoined // ignore: cast_nullable_to_non_nullable
as bool,isPrivate: null == isPrivate ? _self.isPrivate : isPrivate // ignore: cast_nullable_to_non_nullable
as bool,isGlobal: null == isGlobal ? _self.isGlobal : isGlobal // ignore: cast_nullable_to_non_nullable
as bool,communityType: freezed == communityType ? _self.communityType : communityType // ignore: cast_nullable_to_non_nullable
as String?,isDefault: null == isDefault ? _self.isDefault : isDefault // ignore: cast_nullable_to_non_nullable
as bool,isReadonly: null == isReadonly ? _self.isReadonly : isReadonly // ignore: cast_nullable_to_non_nullable
as bool,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,modes: freezed == modes ? _self.modes : modes // ignore: cast_nullable_to_non_nullable
as List<String>?,rules: freezed == rules ? _self.rules : rules // ignore: cast_nullable_to_non_nullable
as List<String>?,createdById: freezed == createdById ? _self.createdById : createdById // ignore: cast_nullable_to_non_nullable
as String?,createdBy: freezed == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as CreatorDto?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,createdAtRaw: freezed == createdAtRaw ? _self.createdAtRaw : createdAtRaw // ignore: cast_nullable_to_non_nullable
as String?,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String?,rejectionReason: freezed == rejectionReason ? _self.rejectionReason : rejectionReason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}
/// Create a copy of CommunityDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CommunityCountsDtoCopyWith<$Res>? get count {
    if (_self.count == null) {
    return null;
  }

  return $CommunityCountsDtoCopyWith<$Res>(_self.count!, (value) {
    return _then(_self.copyWith(count: value));
  });
}/// Create a copy of CommunityDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CreatorDtoCopyWith<$Res>? get createdBy {
    if (_self.createdBy == null) {
    return null;
  }

  return $CreatorDtoCopyWith<$Res>(_self.createdBy!, (value) {
    return _then(_self.copyWith(createdBy: value));
  });
}
}


/// Adds pattern-matching-related methods to [CommunityDto].
extension CommunityDtoPatterns on CommunityDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityDto value)  $default,){
final _that = this;
switch (_that) {
case _CommunityDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityDto value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String? description,  String? image,  String? location,  String? country, @JsonKey(name: 'country_id')  int? countryId, @JsonKey(name: 'interest_ids')  List<int>? interestIds, @JsonKey(name: 'category_name')  String? categoryName, @JsonKey(name: '_count')  CommunityCountsDto? count, @JsonKey(name: 'is_joined')  bool isJoined, @JsonKey(name: 'is_private')  bool isPrivate, @JsonKey(name: 'is_global')  bool isGlobal, @JsonKey(name: 'community_type')  String? communityType, @JsonKey(name: 'is_default')  bool isDefault, @JsonKey(name: 'is_readonly')  bool isReadonly, @JsonKey(name: 'is_active')  bool isActive, @JsonKey(name: 'community_modes')  List<String>? modes,  List<String>? rules, @JsonKey(name: 'created_by_id')  String? createdById,  CreatorDto? createdBy,  String? createdAt, @JsonKey(name: 'created_at')  String? createdAtRaw,  String? status, @JsonKey(name: 'rejection_reason')  String? rejectionReason)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunityDto() when $default != null:
return $default(_that.id,_that.name,_that.description,_that.image,_that.location,_that.country,_that.countryId,_that.interestIds,_that.categoryName,_that.count,_that.isJoined,_that.isPrivate,_that.isGlobal,_that.communityType,_that.isDefault,_that.isReadonly,_that.isActive,_that.modes,_that.rules,_that.createdById,_that.createdBy,_that.createdAt,_that.createdAtRaw,_that.status,_that.rejectionReason);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String? description,  String? image,  String? location,  String? country, @JsonKey(name: 'country_id')  int? countryId, @JsonKey(name: 'interest_ids')  List<int>? interestIds, @JsonKey(name: 'category_name')  String? categoryName, @JsonKey(name: '_count')  CommunityCountsDto? count, @JsonKey(name: 'is_joined')  bool isJoined, @JsonKey(name: 'is_private')  bool isPrivate, @JsonKey(name: 'is_global')  bool isGlobal, @JsonKey(name: 'community_type')  String? communityType, @JsonKey(name: 'is_default')  bool isDefault, @JsonKey(name: 'is_readonly')  bool isReadonly, @JsonKey(name: 'is_active')  bool isActive, @JsonKey(name: 'community_modes')  List<String>? modes,  List<String>? rules, @JsonKey(name: 'created_by_id')  String? createdById,  CreatorDto? createdBy,  String? createdAt, @JsonKey(name: 'created_at')  String? createdAtRaw,  String? status, @JsonKey(name: 'rejection_reason')  String? rejectionReason)  $default,) {final _that = this;
switch (_that) {
case _CommunityDto():
return $default(_that.id,_that.name,_that.description,_that.image,_that.location,_that.country,_that.countryId,_that.interestIds,_that.categoryName,_that.count,_that.isJoined,_that.isPrivate,_that.isGlobal,_that.communityType,_that.isDefault,_that.isReadonly,_that.isActive,_that.modes,_that.rules,_that.createdById,_that.createdBy,_that.createdAt,_that.createdAtRaw,_that.status,_that.rejectionReason);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String? description,  String? image,  String? location,  String? country, @JsonKey(name: 'country_id')  int? countryId, @JsonKey(name: 'interest_ids')  List<int>? interestIds, @JsonKey(name: 'category_name')  String? categoryName, @JsonKey(name: '_count')  CommunityCountsDto? count, @JsonKey(name: 'is_joined')  bool isJoined, @JsonKey(name: 'is_private')  bool isPrivate, @JsonKey(name: 'is_global')  bool isGlobal, @JsonKey(name: 'community_type')  String? communityType, @JsonKey(name: 'is_default')  bool isDefault, @JsonKey(name: 'is_readonly')  bool isReadonly, @JsonKey(name: 'is_active')  bool isActive, @JsonKey(name: 'community_modes')  List<String>? modes,  List<String>? rules, @JsonKey(name: 'created_by_id')  String? createdById,  CreatorDto? createdBy,  String? createdAt, @JsonKey(name: 'created_at')  String? createdAtRaw,  String? status, @JsonKey(name: 'rejection_reason')  String? rejectionReason)?  $default,) {final _that = this;
switch (_that) {
case _CommunityDto() when $default != null:
return $default(_that.id,_that.name,_that.description,_that.image,_that.location,_that.country,_that.countryId,_that.interestIds,_that.categoryName,_that.count,_that.isJoined,_that.isPrivate,_that.isGlobal,_that.communityType,_that.isDefault,_that.isReadonly,_that.isActive,_that.modes,_that.rules,_that.createdById,_that.createdBy,_that.createdAt,_that.createdAtRaw,_that.status,_that.rejectionReason);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunityDto extends CommunityDto {
  const _CommunityDto({required this.id, this.name = '', this.description, this.image, this.location, this.country, @JsonKey(name: 'country_id') this.countryId, @JsonKey(name: 'interest_ids')  List<int>? interestIds, @JsonKey(name: 'category_name') this.categoryName, @JsonKey(name: '_count') this.count, @JsonKey(name: 'is_joined') this.isJoined = false, @JsonKey(name: 'is_private') this.isPrivate = false, @JsonKey(name: 'is_global') this.isGlobal = false, @JsonKey(name: 'community_type') this.communityType, @JsonKey(name: 'is_default') this.isDefault = false, @JsonKey(name: 'is_readonly') this.isReadonly = false, @JsonKey(name: 'is_active') this.isActive = true, @JsonKey(name: 'community_modes')  List<String>? modes,  List<String>? rules, @JsonKey(name: 'created_by_id') this.createdById, this.createdBy, this.createdAt, @JsonKey(name: 'created_at') this.createdAtRaw, this.status, @JsonKey(name: 'rejection_reason') this.rejectionReason}): _interestIds = interestIds,_modes = modes,_rules = rules,super._();
  factory _CommunityDto.fromJson(Map<String, dynamic> json) => _$CommunityDtoFromJson(json);

@override final  String id;
@override@JsonKey() final  String name;
@override final  String? description;
@override final  String? image;
@override final  String? location;
@override final  String? country;
@override@JsonKey(name: 'country_id') final  int? countryId;
 final  List<int>? _interestIds;
@override@JsonKey(name: 'interest_ids') List<int>? get interestIds {
  final value = _interestIds;
  if (value == null) return null;
  if (_interestIds is EqualUnmodifiableListView) return _interestIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

@override@JsonKey(name: 'category_name') final  String? categoryName;
@override@JsonKey(name: '_count') final  CommunityCountsDto? count;
@override@JsonKey(name: 'is_joined') final  bool isJoined;
@override@JsonKey(name: 'is_private') final  bool isPrivate;
@override@JsonKey(name: 'is_global') final  bool isGlobal;
@override@JsonKey(name: 'community_type') final  String? communityType;
@override@JsonKey(name: 'is_default') final  bool isDefault;
@override@JsonKey(name: 'is_readonly') final  bool isReadonly;
@override@JsonKey(name: 'is_active') final  bool isActive;
 final  List<String>? _modes;
@override@JsonKey(name: 'community_modes') List<String>? get modes {
  final value = _modes;
  if (value == null) return null;
  if (_modes is EqualUnmodifiableListView) return _modes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

 final  List<String>? _rules;
@override List<String>? get rules {
  final value = _rules;
  if (value == null) return null;
  if (_rules is EqualUnmodifiableListView) return _rules;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

@override@JsonKey(name: 'created_by_id') final  String? createdById;
@override final  CreatorDto? createdBy;
@override final  String? createdAt;
@override@JsonKey(name: 'created_at') final  String? createdAtRaw;
@override final  String? status;
@override@JsonKey(name: 'rejection_reason') final  String? rejectionReason;

/// Create a copy of CommunityDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityDtoCopyWith<_CommunityDto> get copyWith => __$CommunityDtoCopyWithImpl<_CommunityDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunityDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityDto&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.description, description) || other.description == description)&&(identical(other.image, image) || other.image == image)&&(identical(other.location, location) || other.location == location)&&(identical(other.country, country) || other.country == country)&&(identical(other.countryId, countryId) || other.countryId == countryId)&&const DeepCollectionEquality().equals(other.interestIds, _interestIds)&&(identical(other.categoryName, categoryName) || other.categoryName == categoryName)&&(identical(other.count, count) || other.count == count)&&(identical(other.isJoined, isJoined) || other.isJoined == isJoined)&&(identical(other.isPrivate, isPrivate) || other.isPrivate == isPrivate)&&(identical(other.isGlobal, isGlobal) || other.isGlobal == isGlobal)&&(identical(other.communityType, communityType) || other.communityType == communityType)&&(identical(other.isDefault, isDefault) || other.isDefault == isDefault)&&(identical(other.isReadonly, isReadonly) || other.isReadonly == isReadonly)&&(identical(other.isActive, isActive) || other.isActive == isActive)&&const DeepCollectionEquality().equals(other.modes, _modes)&&const DeepCollectionEquality().equals(other.rules, _rules)&&(identical(other.createdById, createdById) || other.createdById == createdById)&&(identical(other.createdBy, createdBy) || other.createdBy == createdBy)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.createdAtRaw, createdAtRaw) || other.createdAtRaw == createdAtRaw)&&(identical(other.status, status) || other.status == status)&&(identical(other.rejectionReason, rejectionReason) || other.rejectionReason == rejectionReason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,id,name,description,image,location,country,countryId,const DeepCollectionEquality().hash(_interestIds),categoryName,count,isJoined,isPrivate,isGlobal,communityType,isDefault,isReadonly,isActive,const DeepCollectionEquality().hash(_modes),const DeepCollectionEquality().hash(_rules),createdById,createdBy,createdAt,createdAtRaw,status,rejectionReason]);
}

@override
String toString() {
    return 'CommunityDto(id: $id, name: $name, description: $description, image: $image, location: $location, country: $country, countryId: $countryId, interestIds: $interestIds, categoryName: $categoryName, count: $count, isJoined: $isJoined, isPrivate: $isPrivate, isGlobal: $isGlobal, communityType: $communityType, isDefault: $isDefault, isReadonly: $isReadonly, isActive: $isActive, modes: $modes, rules: $rules, createdById: $createdById, createdBy: $createdBy, createdAt: $createdAt, createdAtRaw: $createdAtRaw, status: $status, rejectionReason: $rejectionReason)';
}


}

/// @nodoc
abstract mixin class _$CommunityDtoCopyWith<$Res> implements $CommunityDtoCopyWith<$Res> {
  factory _$CommunityDtoCopyWith(_CommunityDto value, $Res Function(_CommunityDto) _then) = __$CommunityDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String? description, String? image, String? location, String? country,@JsonKey(name: 'country_id') int? countryId,@JsonKey(name: 'interest_ids') List<int>? interestIds,@JsonKey(name: 'category_name') String? categoryName,@JsonKey(name: '_count') CommunityCountsDto? count,@JsonKey(name: 'is_joined') bool isJoined,@JsonKey(name: 'is_private') bool isPrivate,@JsonKey(name: 'is_global') bool isGlobal,@JsonKey(name: 'community_type') String? communityType,@JsonKey(name: 'is_default') bool isDefault,@JsonKey(name: 'is_readonly') bool isReadonly,@JsonKey(name: 'is_active') bool isActive,@JsonKey(name: 'community_modes') List<String>? modes, List<String>? rules,@JsonKey(name: 'created_by_id') String? createdById, CreatorDto? createdBy, String? createdAt,@JsonKey(name: 'created_at') String? createdAtRaw, String? status,@JsonKey(name: 'rejection_reason') String? rejectionReason
});


@override $CommunityCountsDtoCopyWith<$Res>? get count;@override $CreatorDtoCopyWith<$Res>? get createdBy;

}
/// @nodoc
class __$CommunityDtoCopyWithImpl<$Res>
    implements _$CommunityDtoCopyWith<$Res> {
  __$CommunityDtoCopyWithImpl(this._self, this._then);

  final _CommunityDto _self;
  final $Res Function(_CommunityDto) _then;

/// Create a copy of CommunityDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? description = freezed,Object? image = freezed,Object? location = freezed,Object? country = freezed,Object? countryId = freezed,Object? interestIds = freezed,Object? categoryName = freezed,Object? count = freezed,Object? isJoined = null,Object? isPrivate = null,Object? isGlobal = null,Object? communityType = freezed,Object? isDefault = null,Object? isReadonly = null,Object? isActive = null,Object? modes = freezed,Object? rules = freezed,Object? createdById = freezed,Object? createdBy = freezed,Object? createdAt = freezed,Object? createdAtRaw = freezed,Object? status = freezed,Object? rejectionReason = freezed,}) {
  return _then(_CommunityDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,image: freezed == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,countryId: freezed == countryId ? _self.countryId : countryId // ignore: cast_nullable_to_non_nullable
as int?,interestIds: freezed == interestIds ? _self._interestIds : interestIds // ignore: cast_nullable_to_non_nullable
as List<int>?,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,count: freezed == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as CommunityCountsDto?,isJoined: null == isJoined ? _self.isJoined : isJoined // ignore: cast_nullable_to_non_nullable
as bool,isPrivate: null == isPrivate ? _self.isPrivate : isPrivate // ignore: cast_nullable_to_non_nullable
as bool,isGlobal: null == isGlobal ? _self.isGlobal : isGlobal // ignore: cast_nullable_to_non_nullable
as bool,communityType: freezed == communityType ? _self.communityType : communityType // ignore: cast_nullable_to_non_nullable
as String?,isDefault: null == isDefault ? _self.isDefault : isDefault // ignore: cast_nullable_to_non_nullable
as bool,isReadonly: null == isReadonly ? _self.isReadonly : isReadonly // ignore: cast_nullable_to_non_nullable
as bool,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,modes: freezed == modes ? _self._modes : modes // ignore: cast_nullable_to_non_nullable
as List<String>?,rules: freezed == rules ? _self._rules : rules // ignore: cast_nullable_to_non_nullable
as List<String>?,createdById: freezed == createdById ? _self.createdById : createdById // ignore: cast_nullable_to_non_nullable
as String?,createdBy: freezed == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as CreatorDto?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,createdAtRaw: freezed == createdAtRaw ? _self.createdAtRaw : createdAtRaw // ignore: cast_nullable_to_non_nullable
as String?,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String?,rejectionReason: freezed == rejectionReason ? _self.rejectionReason : rejectionReason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

/// Create a copy of CommunityDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CommunityCountsDtoCopyWith<$Res>? get count {
    if (_self.count == null) {
    return null;
  }

  return $CommunityCountsDtoCopyWith<$Res>(_self.count!, (value) {
    return _then(_self.copyWith(count: value));
  });
}/// Create a copy of CommunityDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CreatorDtoCopyWith<$Res>? get createdBy {
    if (_self.createdBy == null) {
    return null;
  }

  return $CreatorDtoCopyWith<$Res>(_self.createdBy!, (value) {
    return _then(_self.copyWith(createdBy: value));
  });
}
}


/// @nodoc
mixin _$CommunityCountsDto {

 int get members; int get posts;
/// Create a copy of CommunityCountsDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityCountsDtoCopyWith<CommunityCountsDto> get copyWith => _$CommunityCountsDtoCopyWithImpl<CommunityCountsDto>(this as CommunityCountsDto, _$identity);

  /// Serializes this CommunityCountsDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CommunityCountsDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityCountsDto&&(identical(other.members, _this.members) || other.members == _this.members)&&(identical(other.posts, _this.posts) || other.posts == _this.posts));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CommunityCountsDto;
  return Object.hash(runtimeType,_this.members,_this.posts);
}

@override
String toString() {
  final _this = this as CommunityCountsDto;
  return 'CommunityCountsDto(members: ${_this.members}, posts: ${_this.posts})';
}


}

/// @nodoc
abstract mixin class $CommunityCountsDtoCopyWith<$Res>  {
  factory $CommunityCountsDtoCopyWith(CommunityCountsDto value, $Res Function(CommunityCountsDto) _then) = _$CommunityCountsDtoCopyWithImpl;
@useResult
$Res call({
 int members, int posts
});




}
/// @nodoc
class _$CommunityCountsDtoCopyWithImpl<$Res>
    implements $CommunityCountsDtoCopyWith<$Res> {
  _$CommunityCountsDtoCopyWithImpl(this._self, this._then);

  final CommunityCountsDto _self;
  final $Res Function(CommunityCountsDto) _then;

/// Create a copy of CommunityCountsDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? members = null,Object? posts = null,}) {
  return _then(CommunityCountsDto(
members: null == members ? _self.members : members // ignore: cast_nullable_to_non_nullable
as int,posts: null == posts ? _self.posts : posts // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [CommunityCountsDto].
extension CommunityCountsDtoPatterns on CommunityCountsDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityCountsDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityCountsDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityCountsDto value)  $default,){
final _that = this;
switch (_that) {
case _CommunityCountsDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityCountsDto value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityCountsDto() when $default != null:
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
case _CommunityCountsDto() when $default != null:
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
case _CommunityCountsDto():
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
case _CommunityCountsDto() when $default != null:
return $default(_that.members,_that.posts);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunityCountsDto implements CommunityCountsDto {
  const _CommunityCountsDto({this.members = 0, this.posts = 0});
  factory _CommunityCountsDto.fromJson(Map<String, dynamic> json) => _$CommunityCountsDtoFromJson(json);

@override@JsonKey() final  int members;
@override@JsonKey() final  int posts;

/// Create a copy of CommunityCountsDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityCountsDtoCopyWith<_CommunityCountsDto> get copyWith => __$CommunityCountsDtoCopyWithImpl<_CommunityCountsDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunityCountsDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityCountsDto&&(identical(other.members, members) || other.members == members)&&(identical(other.posts, posts) || other.posts == posts));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,members,posts);
}

@override
String toString() {
    return 'CommunityCountsDto(members: $members, posts: $posts)';
}


}

/// @nodoc
abstract mixin class _$CommunityCountsDtoCopyWith<$Res> implements $CommunityCountsDtoCopyWith<$Res> {
  factory _$CommunityCountsDtoCopyWith(_CommunityCountsDto value, $Res Function(_CommunityCountsDto) _then) = __$CommunityCountsDtoCopyWithImpl;
@override @useResult
$Res call({
 int members, int posts
});




}
/// @nodoc
class __$CommunityCountsDtoCopyWithImpl<$Res>
    implements _$CommunityCountsDtoCopyWith<$Res> {
  __$CommunityCountsDtoCopyWithImpl(this._self, this._then);

  final _CommunityCountsDto _self;
  final $Res Function(_CommunityCountsDto) _then;

/// Create a copy of CommunityCountsDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? members = null,Object? posts = null,}) {
  return _then(_CommunityCountsDto(
members: null == members ? _self.members : members // ignore: cast_nullable_to_non_nullable
as int,posts: null == posts ? _self.posts : posts // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$CreatorDto {

 String? get id; String? get userName; String? get displayName;
/// Create a copy of CreatorDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CreatorDtoCopyWith<CreatorDto> get copyWith => _$CreatorDtoCopyWithImpl<CreatorDto>(this as CreatorDto, _$identity);

  /// Serializes this CreatorDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CreatorDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CreatorDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.userName, _this.userName) || other.userName == _this.userName)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CreatorDto;
  return Object.hash(runtimeType,_this.id,_this.userName,_this.displayName);
}

@override
String toString() {
  final _this = this as CreatorDto;
  return 'CreatorDto(id: ${_this.id}, userName: ${_this.userName}, displayName: ${_this.displayName})';
}


}

/// @nodoc
abstract mixin class $CreatorDtoCopyWith<$Res>  {
  factory $CreatorDtoCopyWith(CreatorDto value, $Res Function(CreatorDto) _then) = _$CreatorDtoCopyWithImpl;
@useResult
$Res call({
 String? id, String? userName, String? displayName
});




}
/// @nodoc
class _$CreatorDtoCopyWithImpl<$Res>
    implements $CreatorDtoCopyWith<$Res> {
  _$CreatorDtoCopyWithImpl(this._self, this._then);

  final CreatorDto _self;
  final $Res Function(CreatorDto) _then;

/// Create a copy of CreatorDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? userName = freezed,Object? displayName = freezed,}) {
  return _then(CreatorDto(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,userName: freezed == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String?,displayName: freezed == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [CreatorDto].
extension CreatorDtoPatterns on CreatorDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CreatorDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CreatorDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CreatorDto value)  $default,){
final _that = this;
switch (_that) {
case _CreatorDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CreatorDto value)?  $default,){
final _that = this;
switch (_that) {
case _CreatorDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id,  String? userName,  String? displayName)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CreatorDto() when $default != null:
return $default(_that.id,_that.userName,_that.displayName);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id,  String? userName,  String? displayName)  $default,) {final _that = this;
switch (_that) {
case _CreatorDto():
return $default(_that.id,_that.userName,_that.displayName);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id,  String? userName,  String? displayName)?  $default,) {final _that = this;
switch (_that) {
case _CreatorDto() when $default != null:
return $default(_that.id,_that.userName,_that.displayName);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CreatorDto extends CreatorDto {
  const _CreatorDto({this.id, this.userName, this.displayName}): super._();
  factory _CreatorDto.fromJson(Map<String, dynamic> json) => _$CreatorDtoFromJson(json);

@override final  String? id;
@override final  String? userName;
@override final  String? displayName;

/// Create a copy of CreatorDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CreatorDtoCopyWith<_CreatorDto> get copyWith => __$CreatorDtoCopyWithImpl<_CreatorDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CreatorDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CreatorDto&&(identical(other.id, id) || other.id == id)&&(identical(other.userName, userName) || other.userName == userName)&&(identical(other.displayName, displayName) || other.displayName == displayName));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,userName,displayName);
}

@override
String toString() {
    return 'CreatorDto(id: $id, userName: $userName, displayName: $displayName)';
}


}

/// @nodoc
abstract mixin class _$CreatorDtoCopyWith<$Res> implements $CreatorDtoCopyWith<$Res> {
  factory _$CreatorDtoCopyWith(_CreatorDto value, $Res Function(_CreatorDto) _then) = __$CreatorDtoCopyWithImpl;
@override @useResult
$Res call({
 String? id, String? userName, String? displayName
});




}
/// @nodoc
class __$CreatorDtoCopyWithImpl<$Res>
    implements _$CreatorDtoCopyWith<$Res> {
  __$CreatorDtoCopyWithImpl(this._self, this._then);

  final _CreatorDto _self;
  final $Res Function(_CreatorDto) _then;

/// Create a copy of CreatorDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? userName = freezed,Object? displayName = freezed,}) {
  return _then(_CreatorDto(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,userName: freezed == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String?,displayName: freezed == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$MemberDto {

 String get id; String? get joinedAt; MemberUserDto get user;
/// Create a copy of MemberDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MemberDtoCopyWith<MemberDto> get copyWith => _$MemberDtoCopyWithImpl<MemberDto>(this as MemberDto, _$identity);

  /// Serializes this MemberDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MemberDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MemberDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.joinedAt, _this.joinedAt) || other.joinedAt == _this.joinedAt)&&(identical(other.user, _this.user) || other.user == _this.user));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MemberDto;
  return Object.hash(runtimeType,_this.id,_this.joinedAt,_this.user);
}

@override
String toString() {
  final _this = this as MemberDto;
  return 'MemberDto(id: ${_this.id}, joinedAt: ${_this.joinedAt}, user: ${_this.user})';
}


}

/// @nodoc
abstract mixin class $MemberDtoCopyWith<$Res>  {
  factory $MemberDtoCopyWith(MemberDto value, $Res Function(MemberDto) _then) = _$MemberDtoCopyWithImpl;
@useResult
$Res call({
 String id, String? joinedAt, MemberUserDto user
});


$MemberUserDtoCopyWith<$Res> get user;

}
/// @nodoc
class _$MemberDtoCopyWithImpl<$Res>
    implements $MemberDtoCopyWith<$Res> {
  _$MemberDtoCopyWithImpl(this._self, this._then);

  final MemberDto _self;
  final $Res Function(MemberDto) _then;

/// Create a copy of MemberDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? joinedAt = freezed,Object? user = null,}) {
  return _then(MemberDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,joinedAt: freezed == joinedAt ? _self.joinedAt : joinedAt // ignore: cast_nullable_to_non_nullable
as String?,user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as MemberUserDto,
  ));
}
/// Create a copy of MemberDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberUserDtoCopyWith<$Res> get user {
  
  return $MemberUserDtoCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}


/// Adds pattern-matching-related methods to [MemberDto].
extension MemberDtoPatterns on MemberDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MemberDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MemberDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MemberDto value)  $default,){
final _that = this;
switch (_that) {
case _MemberDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MemberDto value)?  $default,){
final _that = this;
switch (_that) {
case _MemberDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String? joinedAt,  MemberUserDto user)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MemberDto() when $default != null:
return $default(_that.id,_that.joinedAt,_that.user);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String? joinedAt,  MemberUserDto user)  $default,) {final _that = this;
switch (_that) {
case _MemberDto():
return $default(_that.id,_that.joinedAt,_that.user);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String? joinedAt,  MemberUserDto user)?  $default,) {final _that = this;
switch (_that) {
case _MemberDto() when $default != null:
return $default(_that.id,_that.joinedAt,_that.user);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MemberDto extends MemberDto {
  const _MemberDto({required this.id, this.joinedAt, required this.user}): super._();
  factory _MemberDto.fromJson(Map<String, dynamic> json) => _$MemberDtoFromJson(json);

@override final  String id;
@override final  String? joinedAt;
@override final  MemberUserDto user;

/// Create a copy of MemberDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MemberDtoCopyWith<_MemberDto> get copyWith => __$MemberDtoCopyWithImpl<_MemberDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MemberDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MemberDto&&(identical(other.id, id) || other.id == id)&&(identical(other.joinedAt, joinedAt) || other.joinedAt == joinedAt)&&(identical(other.user, user) || other.user == user));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,joinedAt,user);
}

@override
String toString() {
    return 'MemberDto(id: $id, joinedAt: $joinedAt, user: $user)';
}


}

/// @nodoc
abstract mixin class _$MemberDtoCopyWith<$Res> implements $MemberDtoCopyWith<$Res> {
  factory _$MemberDtoCopyWith(_MemberDto value, $Res Function(_MemberDto) _then) = __$MemberDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String? joinedAt, MemberUserDto user
});


@override $MemberUserDtoCopyWith<$Res> get user;

}
/// @nodoc
class __$MemberDtoCopyWithImpl<$Res>
    implements _$MemberDtoCopyWith<$Res> {
  __$MemberDtoCopyWithImpl(this._self, this._then);

  final _MemberDto _self;
  final $Res Function(_MemberDto) _then;

/// Create a copy of MemberDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? joinedAt = freezed,Object? user = null,}) {
  return _then(_MemberDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,joinedAt: freezed == joinedAt ? _self.joinedAt : joinedAt // ignore: cast_nullable_to_non_nullable
as String?,user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as MemberUserDto,
  ));
}

/// Create a copy of MemberDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberUserDtoCopyWith<$Res> get user {
  
  return $MemberUserDtoCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}


/// @nodoc
mixin _$MemberUserDto {

 String get id; String? get userName; String? get displayName; String? get avatar; String? get country;
/// Create a copy of MemberUserDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MemberUserDtoCopyWith<MemberUserDto> get copyWith => _$MemberUserDtoCopyWithImpl<MemberUserDto>(this as MemberUserDto, _$identity);

  /// Serializes this MemberUserDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MemberUserDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MemberUserDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.userName, _this.userName) || other.userName == _this.userName)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.avatar, _this.avatar) || other.avatar == _this.avatar)&&(identical(other.country, _this.country) || other.country == _this.country));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MemberUserDto;
  return Object.hash(runtimeType,_this.id,_this.userName,_this.displayName,_this.avatar,_this.country);
}

@override
String toString() {
  final _this = this as MemberUserDto;
  return 'MemberUserDto(id: ${_this.id}, userName: ${_this.userName}, displayName: ${_this.displayName}, avatar: ${_this.avatar}, country: ${_this.country})';
}


}

/// @nodoc
abstract mixin class $MemberUserDtoCopyWith<$Res>  {
  factory $MemberUserDtoCopyWith(MemberUserDto value, $Res Function(MemberUserDto) _then) = _$MemberUserDtoCopyWithImpl;
@useResult
$Res call({
 String id, String? userName, String? displayName, String? avatar, String? country
});




}
/// @nodoc
class _$MemberUserDtoCopyWithImpl<$Res>
    implements $MemberUserDtoCopyWith<$Res> {
  _$MemberUserDtoCopyWithImpl(this._self, this._then);

  final MemberUserDto _self;
  final $Res Function(MemberUserDto) _then;

/// Create a copy of MemberUserDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? userName = freezed,Object? displayName = freezed,Object? avatar = freezed,Object? country = freezed,}) {
  return _then(MemberUserDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,userName: freezed == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String?,displayName: freezed == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String?,avatar: freezed == avatar ? _self.avatar : avatar // ignore: cast_nullable_to_non_nullable
as String?,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [MemberUserDto].
extension MemberUserDtoPatterns on MemberUserDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MemberUserDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MemberUserDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MemberUserDto value)  $default,){
final _that = this;
switch (_that) {
case _MemberUserDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MemberUserDto value)?  $default,){
final _that = this;
switch (_that) {
case _MemberUserDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String? userName,  String? displayName,  String? avatar,  String? country)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MemberUserDto() when $default != null:
return $default(_that.id,_that.userName,_that.displayName,_that.avatar,_that.country);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String? userName,  String? displayName,  String? avatar,  String? country)  $default,) {final _that = this;
switch (_that) {
case _MemberUserDto():
return $default(_that.id,_that.userName,_that.displayName,_that.avatar,_that.country);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String? userName,  String? displayName,  String? avatar,  String? country)?  $default,) {final _that = this;
switch (_that) {
case _MemberUserDto() when $default != null:
return $default(_that.id,_that.userName,_that.displayName,_that.avatar,_that.country);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MemberUserDto implements MemberUserDto {
  const _MemberUserDto({required this.id, this.userName, this.displayName, this.avatar, this.country});
  factory _MemberUserDto.fromJson(Map<String, dynamic> json) => _$MemberUserDtoFromJson(json);

@override final  String id;
@override final  String? userName;
@override final  String? displayName;
@override final  String? avatar;
@override final  String? country;

/// Create a copy of MemberUserDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MemberUserDtoCopyWith<_MemberUserDto> get copyWith => __$MemberUserDtoCopyWithImpl<_MemberUserDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MemberUserDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MemberUserDto&&(identical(other.id, id) || other.id == id)&&(identical(other.userName, userName) || other.userName == userName)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatar, avatar) || other.avatar == avatar)&&(identical(other.country, country) || other.country == country));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,userName,displayName,avatar,country);
}

@override
String toString() {
    return 'MemberUserDto(id: $id, userName: $userName, displayName: $displayName, avatar: $avatar, country: $country)';
}


}

/// @nodoc
abstract mixin class _$MemberUserDtoCopyWith<$Res> implements $MemberUserDtoCopyWith<$Res> {
  factory _$MemberUserDtoCopyWith(_MemberUserDto value, $Res Function(_MemberUserDto) _then) = __$MemberUserDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String? userName, String? displayName, String? avatar, String? country
});




}
/// @nodoc
class __$MemberUserDtoCopyWithImpl<$Res>
    implements _$MemberUserDtoCopyWith<$Res> {
  __$MemberUserDtoCopyWithImpl(this._self, this._then);

  final _MemberUserDto _self;
  final $Res Function(_MemberUserDto) _then;

/// Create a copy of MemberUserDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? userName = freezed,Object? displayName = freezed,Object? avatar = freezed,Object? country = freezed,}) {
  return _then(_MemberUserDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,userName: freezed == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String?,displayName: freezed == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String?,avatar: freezed == avatar ? _self.avatar : avatar // ignore: cast_nullable_to_non_nullable
as String?,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
