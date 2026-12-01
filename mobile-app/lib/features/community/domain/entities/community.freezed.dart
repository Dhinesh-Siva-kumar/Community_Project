// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'community.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Community {

 String get id; String get name; String get description; String? get image; String? get location; String? get country; int? get countryId; List<int> get interestIds; String? get categoryName; int get memberCount; int get postCount; bool get isJoined; bool get isPrivate; bool get isGlobal; bool get isHub; bool get isDefault;/// The official community: nobody can leave it (the server refuses).
 bool get isReadonly;/// Admins can see inactive communities (`is_active = false`).
 bool get isActive;/// Backend `community_modes`: `HELP`, `EMERGENCY`, `ENQUIRE`.
 List<String> get modes; List<String> get rules; String? get createdById; String? get createdByName; String? get createdByUserName; DateTime? get createdAt;/// `PENDING`, `APPROVED`, `REJECTED` or `NEEDS_INFO`.
 String get status; String? get rejectionReason;
/// Create a copy of Community
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityCopyWith<Community> get copyWith => _$CommunityCopyWithImpl<Community>(this as Community, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Community;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Community&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.description, _this.description) || other.description == _this.description)&&(identical(other.image, _this.image) || other.image == _this.image)&&(identical(other.location, _this.location) || other.location == _this.location)&&(identical(other.country, _this.country) || other.country == _this.country)&&(identical(other.countryId, _this.countryId) || other.countryId == _this.countryId)&&const DeepCollectionEquality().equals(other.interestIds, _this.interestIds)&&(identical(other.categoryName, _this.categoryName) || other.categoryName == _this.categoryName)&&(identical(other.memberCount, _this.memberCount) || other.memberCount == _this.memberCount)&&(identical(other.postCount, _this.postCount) || other.postCount == _this.postCount)&&(identical(other.isJoined, _this.isJoined) || other.isJoined == _this.isJoined)&&(identical(other.isPrivate, _this.isPrivate) || other.isPrivate == _this.isPrivate)&&(identical(other.isGlobal, _this.isGlobal) || other.isGlobal == _this.isGlobal)&&(identical(other.isHub, _this.isHub) || other.isHub == _this.isHub)&&(identical(other.isDefault, _this.isDefault) || other.isDefault == _this.isDefault)&&(identical(other.isReadonly, _this.isReadonly) || other.isReadonly == _this.isReadonly)&&(identical(other.isActive, _this.isActive) || other.isActive == _this.isActive)&&const DeepCollectionEquality().equals(other.modes, _this.modes)&&const DeepCollectionEquality().equals(other.rules, _this.rules)&&(identical(other.createdById, _this.createdById) || other.createdById == _this.createdById)&&(identical(other.createdByName, _this.createdByName) || other.createdByName == _this.createdByName)&&(identical(other.createdByUserName, _this.createdByUserName) || other.createdByUserName == _this.createdByUserName)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.rejectionReason, _this.rejectionReason) || other.rejectionReason == _this.rejectionReason));
}


@override
int get hashCode {
  final _this = this as Community;
  return Object.hashAll([runtimeType,_this.id,_this.name,_this.description,_this.image,_this.location,_this.country,_this.countryId,const DeepCollectionEquality().hash(_this.interestIds),_this.categoryName,_this.memberCount,_this.postCount,_this.isJoined,_this.isPrivate,_this.isGlobal,_this.isHub,_this.isDefault,_this.isReadonly,_this.isActive,const DeepCollectionEquality().hash(_this.modes),const DeepCollectionEquality().hash(_this.rules),_this.createdById,_this.createdByName,_this.createdByUserName,_this.createdAt,_this.status,_this.rejectionReason]);
}

@override
String toString() {
  final _this = this as Community;
  return 'Community(id: ${_this.id}, name: ${_this.name}, description: ${_this.description}, image: ${_this.image}, location: ${_this.location}, country: ${_this.country}, countryId: ${_this.countryId}, interestIds: ${_this.interestIds}, categoryName: ${_this.categoryName}, memberCount: ${_this.memberCount}, postCount: ${_this.postCount}, isJoined: ${_this.isJoined}, isPrivate: ${_this.isPrivate}, isGlobal: ${_this.isGlobal}, isHub: ${_this.isHub}, isDefault: ${_this.isDefault}, isReadonly: ${_this.isReadonly}, isActive: ${_this.isActive}, modes: ${_this.modes}, rules: ${_this.rules}, createdById: ${_this.createdById}, createdByName: ${_this.createdByName}, createdByUserName: ${_this.createdByUserName}, createdAt: ${_this.createdAt}, status: ${_this.status}, rejectionReason: ${_this.rejectionReason})';
}


}

/// @nodoc
abstract mixin class $CommunityCopyWith<$Res>  {
  factory $CommunityCopyWith(Community value, $Res Function(Community) _then) = _$CommunityCopyWithImpl;
@useResult
$Res call({
 String id, String name, String description, String? image, String? location, String? country, int? countryId, List<int> interestIds, String? categoryName, int memberCount, int postCount, bool isJoined, bool isPrivate, bool isGlobal, bool isHub, bool isDefault, bool isReadonly, bool isActive, List<String> modes, List<String> rules, String? createdById, String? createdByName, String? createdByUserName, DateTime? createdAt, String status, String? rejectionReason
});




}
/// @nodoc
class _$CommunityCopyWithImpl<$Res>
    implements $CommunityCopyWith<$Res> {
  _$CommunityCopyWithImpl(this._self, this._then);

  final Community _self;
  final $Res Function(Community) _then;

/// Create a copy of Community
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? description = null,Object? image = freezed,Object? location = freezed,Object? country = freezed,Object? countryId = freezed,Object? interestIds = null,Object? categoryName = freezed,Object? memberCount = null,Object? postCount = null,Object? isJoined = null,Object? isPrivate = null,Object? isGlobal = null,Object? isHub = null,Object? isDefault = null,Object? isReadonly = null,Object? isActive = null,Object? modes = null,Object? rules = null,Object? createdById = freezed,Object? createdByName = freezed,Object? createdByUserName = freezed,Object? createdAt = freezed,Object? status = null,Object? rejectionReason = freezed,}) {
  return _then(Community(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,image: freezed == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,countryId: freezed == countryId ? _self.countryId : countryId // ignore: cast_nullable_to_non_nullable
as int?,interestIds: null == interestIds ? _self.interestIds : interestIds // ignore: cast_nullable_to_non_nullable
as List<int>,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,postCount: null == postCount ? _self.postCount : postCount // ignore: cast_nullable_to_non_nullable
as int,isJoined: null == isJoined ? _self.isJoined : isJoined // ignore: cast_nullable_to_non_nullable
as bool,isPrivate: null == isPrivate ? _self.isPrivate : isPrivate // ignore: cast_nullable_to_non_nullable
as bool,isGlobal: null == isGlobal ? _self.isGlobal : isGlobal // ignore: cast_nullable_to_non_nullable
as bool,isHub: null == isHub ? _self.isHub : isHub // ignore: cast_nullable_to_non_nullable
as bool,isDefault: null == isDefault ? _self.isDefault : isDefault // ignore: cast_nullable_to_non_nullable
as bool,isReadonly: null == isReadonly ? _self.isReadonly : isReadonly // ignore: cast_nullable_to_non_nullable
as bool,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,modes: null == modes ? _self.modes : modes // ignore: cast_nullable_to_non_nullable
as List<String>,rules: null == rules ? _self.rules : rules // ignore: cast_nullable_to_non_nullable
as List<String>,createdById: freezed == createdById ? _self.createdById : createdById // ignore: cast_nullable_to_non_nullable
as String?,createdByName: freezed == createdByName ? _self.createdByName : createdByName // ignore: cast_nullable_to_non_nullable
as String?,createdByUserName: freezed == createdByUserName ? _self.createdByUserName : createdByUserName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,rejectionReason: freezed == rejectionReason ? _self.rejectionReason : rejectionReason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [Community].
extension CommunityPatterns on Community {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Community value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Community() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Community value)  $default,){
final _that = this;
switch (_that) {
case _Community():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Community value)?  $default,){
final _that = this;
switch (_that) {
case _Community() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String description,  String? image,  String? location,  String? country,  int? countryId,  List<int> interestIds,  String? categoryName,  int memberCount,  int postCount,  bool isJoined,  bool isPrivate,  bool isGlobal,  bool isHub,  bool isDefault,  bool isReadonly,  bool isActive,  List<String> modes,  List<String> rules,  String? createdById,  String? createdByName,  String? createdByUserName,  DateTime? createdAt,  String status,  String? rejectionReason)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Community() when $default != null:
return $default(_that.id,_that.name,_that.description,_that.image,_that.location,_that.country,_that.countryId,_that.interestIds,_that.categoryName,_that.memberCount,_that.postCount,_that.isJoined,_that.isPrivate,_that.isGlobal,_that.isHub,_that.isDefault,_that.isReadonly,_that.isActive,_that.modes,_that.rules,_that.createdById,_that.createdByName,_that.createdByUserName,_that.createdAt,_that.status,_that.rejectionReason);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String description,  String? image,  String? location,  String? country,  int? countryId,  List<int> interestIds,  String? categoryName,  int memberCount,  int postCount,  bool isJoined,  bool isPrivate,  bool isGlobal,  bool isHub,  bool isDefault,  bool isReadonly,  bool isActive,  List<String> modes,  List<String> rules,  String? createdById,  String? createdByName,  String? createdByUserName,  DateTime? createdAt,  String status,  String? rejectionReason)  $default,) {final _that = this;
switch (_that) {
case _Community():
return $default(_that.id,_that.name,_that.description,_that.image,_that.location,_that.country,_that.countryId,_that.interestIds,_that.categoryName,_that.memberCount,_that.postCount,_that.isJoined,_that.isPrivate,_that.isGlobal,_that.isHub,_that.isDefault,_that.isReadonly,_that.isActive,_that.modes,_that.rules,_that.createdById,_that.createdByName,_that.createdByUserName,_that.createdAt,_that.status,_that.rejectionReason);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String description,  String? image,  String? location,  String? country,  int? countryId,  List<int> interestIds,  String? categoryName,  int memberCount,  int postCount,  bool isJoined,  bool isPrivate,  bool isGlobal,  bool isHub,  bool isDefault,  bool isReadonly,  bool isActive,  List<String> modes,  List<String> rules,  String? createdById,  String? createdByName,  String? createdByUserName,  DateTime? createdAt,  String status,  String? rejectionReason)?  $default,) {final _that = this;
switch (_that) {
case _Community() when $default != null:
return $default(_that.id,_that.name,_that.description,_that.image,_that.location,_that.country,_that.countryId,_that.interestIds,_that.categoryName,_that.memberCount,_that.postCount,_that.isJoined,_that.isPrivate,_that.isGlobal,_that.isHub,_that.isDefault,_that.isReadonly,_that.isActive,_that.modes,_that.rules,_that.createdById,_that.createdByName,_that.createdByUserName,_that.createdAt,_that.status,_that.rejectionReason);case _:
  return null;

}
}

}

/// @nodoc


class _Community extends Community {
  const _Community({required this.id, required this.name, this.description = '', this.image, this.location, this.country, this.countryId,  List<int> interestIds = const [], this.categoryName, this.memberCount = 0, this.postCount = 0, this.isJoined = false, this.isPrivate = false, this.isGlobal = false, this.isHub = false, this.isDefault = false, this.isReadonly = false, this.isActive = true,  List<String> modes = const [],  List<String> rules = const [], this.createdById, this.createdByName, this.createdByUserName, this.createdAt, this.status = 'APPROVED', this.rejectionReason}): _interestIds = interestIds,_modes = modes,_rules = rules,super._();
  

@override final  String id;
@override final  String name;
@override@JsonKey() final  String description;
@override final  String? image;
@override final  String? location;
@override final  String? country;
@override final  int? countryId;
 final  List<int> _interestIds;
@override@JsonKey() List<int> get interestIds {
  if (_interestIds is EqualUnmodifiableListView) return _interestIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_interestIds);
}

@override final  String? categoryName;
@override@JsonKey() final  int memberCount;
@override@JsonKey() final  int postCount;
@override@JsonKey() final  bool isJoined;
@override@JsonKey() final  bool isPrivate;
@override@JsonKey() final  bool isGlobal;
@override@JsonKey() final  bool isHub;
@override@JsonKey() final  bool isDefault;
/// The official community: nobody can leave it (the server refuses).
@override@JsonKey() final  bool isReadonly;
/// Admins can see inactive communities (`is_active = false`).
@override@JsonKey() final  bool isActive;
/// Backend `community_modes`: `HELP`, `EMERGENCY`, `ENQUIRE`.
 final  List<String> _modes;
/// Backend `community_modes`: `HELP`, `EMERGENCY`, `ENQUIRE`.
@override@JsonKey() List<String> get modes {
  if (_modes is EqualUnmodifiableListView) return _modes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_modes);
}

 final  List<String> _rules;
@override@JsonKey() List<String> get rules {
  if (_rules is EqualUnmodifiableListView) return _rules;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_rules);
}

@override final  String? createdById;
@override final  String? createdByName;
@override final  String? createdByUserName;
@override final  DateTime? createdAt;
/// `PENDING`, `APPROVED`, `REJECTED` or `NEEDS_INFO`.
@override@JsonKey() final  String status;
@override final  String? rejectionReason;

/// Create a copy of Community
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityCopyWith<_Community> get copyWith => __$CommunityCopyWithImpl<_Community>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Community&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.description, description) || other.description == description)&&(identical(other.image, image) || other.image == image)&&(identical(other.location, location) || other.location == location)&&(identical(other.country, country) || other.country == country)&&(identical(other.countryId, countryId) || other.countryId == countryId)&&const DeepCollectionEquality().equals(other.interestIds, _interestIds)&&(identical(other.categoryName, categoryName) || other.categoryName == categoryName)&&(identical(other.memberCount, memberCount) || other.memberCount == memberCount)&&(identical(other.postCount, postCount) || other.postCount == postCount)&&(identical(other.isJoined, isJoined) || other.isJoined == isJoined)&&(identical(other.isPrivate, isPrivate) || other.isPrivate == isPrivate)&&(identical(other.isGlobal, isGlobal) || other.isGlobal == isGlobal)&&(identical(other.isHub, isHub) || other.isHub == isHub)&&(identical(other.isDefault, isDefault) || other.isDefault == isDefault)&&(identical(other.isReadonly, isReadonly) || other.isReadonly == isReadonly)&&(identical(other.isActive, isActive) || other.isActive == isActive)&&const DeepCollectionEquality().equals(other.modes, _modes)&&const DeepCollectionEquality().equals(other.rules, _rules)&&(identical(other.createdById, createdById) || other.createdById == createdById)&&(identical(other.createdByName, createdByName) || other.createdByName == createdByName)&&(identical(other.createdByUserName, createdByUserName) || other.createdByUserName == createdByUserName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.status, status) || other.status == status)&&(identical(other.rejectionReason, rejectionReason) || other.rejectionReason == rejectionReason));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,id,name,description,image,location,country,countryId,const DeepCollectionEquality().hash(_interestIds),categoryName,memberCount,postCount,isJoined,isPrivate,isGlobal,isHub,isDefault,isReadonly,isActive,const DeepCollectionEquality().hash(_modes),const DeepCollectionEquality().hash(_rules),createdById,createdByName,createdByUserName,createdAt,status,rejectionReason]);
}

@override
String toString() {
    return 'Community(id: $id, name: $name, description: $description, image: $image, location: $location, country: $country, countryId: $countryId, interestIds: $interestIds, categoryName: $categoryName, memberCount: $memberCount, postCount: $postCount, isJoined: $isJoined, isPrivate: $isPrivate, isGlobal: $isGlobal, isHub: $isHub, isDefault: $isDefault, isReadonly: $isReadonly, isActive: $isActive, modes: $modes, rules: $rules, createdById: $createdById, createdByName: $createdByName, createdByUserName: $createdByUserName, createdAt: $createdAt, status: $status, rejectionReason: $rejectionReason)';
}


}

/// @nodoc
abstract mixin class _$CommunityCopyWith<$Res> implements $CommunityCopyWith<$Res> {
  factory _$CommunityCopyWith(_Community value, $Res Function(_Community) _then) = __$CommunityCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String description, String? image, String? location, String? country, int? countryId, List<int> interestIds, String? categoryName, int memberCount, int postCount, bool isJoined, bool isPrivate, bool isGlobal, bool isHub, bool isDefault, bool isReadonly, bool isActive, List<String> modes, List<String> rules, String? createdById, String? createdByName, String? createdByUserName, DateTime? createdAt, String status, String? rejectionReason
});




}
/// @nodoc
class __$CommunityCopyWithImpl<$Res>
    implements _$CommunityCopyWith<$Res> {
  __$CommunityCopyWithImpl(this._self, this._then);

  final _Community _self;
  final $Res Function(_Community) _then;

/// Create a copy of Community
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? description = null,Object? image = freezed,Object? location = freezed,Object? country = freezed,Object? countryId = freezed,Object? interestIds = null,Object? categoryName = freezed,Object? memberCount = null,Object? postCount = null,Object? isJoined = null,Object? isPrivate = null,Object? isGlobal = null,Object? isHub = null,Object? isDefault = null,Object? isReadonly = null,Object? isActive = null,Object? modes = null,Object? rules = null,Object? createdById = freezed,Object? createdByName = freezed,Object? createdByUserName = freezed,Object? createdAt = freezed,Object? status = null,Object? rejectionReason = freezed,}) {
  return _then(_Community(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,image: freezed == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,countryId: freezed == countryId ? _self.countryId : countryId // ignore: cast_nullable_to_non_nullable
as int?,interestIds: null == interestIds ? _self._interestIds : interestIds // ignore: cast_nullable_to_non_nullable
as List<int>,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,postCount: null == postCount ? _self.postCount : postCount // ignore: cast_nullable_to_non_nullable
as int,isJoined: null == isJoined ? _self.isJoined : isJoined // ignore: cast_nullable_to_non_nullable
as bool,isPrivate: null == isPrivate ? _self.isPrivate : isPrivate // ignore: cast_nullable_to_non_nullable
as bool,isGlobal: null == isGlobal ? _self.isGlobal : isGlobal // ignore: cast_nullable_to_non_nullable
as bool,isHub: null == isHub ? _self.isHub : isHub // ignore: cast_nullable_to_non_nullable
as bool,isDefault: null == isDefault ? _self.isDefault : isDefault // ignore: cast_nullable_to_non_nullable
as bool,isReadonly: null == isReadonly ? _self.isReadonly : isReadonly // ignore: cast_nullable_to_non_nullable
as bool,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,modes: null == modes ? _self._modes : modes // ignore: cast_nullable_to_non_nullable
as List<String>,rules: null == rules ? _self._rules : rules // ignore: cast_nullable_to_non_nullable
as List<String>,createdById: freezed == createdById ? _self.createdById : createdById // ignore: cast_nullable_to_non_nullable
as String?,createdByName: freezed == createdByName ? _self.createdByName : createdByName // ignore: cast_nullable_to_non_nullable
as String?,createdByUserName: freezed == createdByUserName ? _self.createdByUserName : createdByUserName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,rejectionReason: freezed == rejectionReason ? _self.rejectionReason : rejectionReason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$CommunityMember {

 String get userId; String get displayName; String get userName; String? get avatar; String? get country; DateTime? get joinedAt;
/// Create a copy of CommunityMember
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityMemberCopyWith<CommunityMember> get copyWith => _$CommunityMemberCopyWithImpl<CommunityMember>(this as CommunityMember, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as CommunityMember;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityMember&&(identical(other.userId, _this.userId) || other.userId == _this.userId)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.userName, _this.userName) || other.userName == _this.userName)&&(identical(other.avatar, _this.avatar) || other.avatar == _this.avatar)&&(identical(other.country, _this.country) || other.country == _this.country)&&(identical(other.joinedAt, _this.joinedAt) || other.joinedAt == _this.joinedAt));
}


@override
int get hashCode {
  final _this = this as CommunityMember;
  return Object.hash(runtimeType,_this.userId,_this.displayName,_this.userName,_this.avatar,_this.country,_this.joinedAt);
}

@override
String toString() {
  final _this = this as CommunityMember;
  return 'CommunityMember(userId: ${_this.userId}, displayName: ${_this.displayName}, userName: ${_this.userName}, avatar: ${_this.avatar}, country: ${_this.country}, joinedAt: ${_this.joinedAt})';
}


}

/// @nodoc
abstract mixin class $CommunityMemberCopyWith<$Res>  {
  factory $CommunityMemberCopyWith(CommunityMember value, $Res Function(CommunityMember) _then) = _$CommunityMemberCopyWithImpl;
@useResult
$Res call({
 String userId, String displayName, String userName, String? avatar, String? country, DateTime? joinedAt
});




}
/// @nodoc
class _$CommunityMemberCopyWithImpl<$Res>
    implements $CommunityMemberCopyWith<$Res> {
  _$CommunityMemberCopyWithImpl(this._self, this._then);

  final CommunityMember _self;
  final $Res Function(CommunityMember) _then;

/// Create a copy of CommunityMember
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = null,Object? displayName = null,Object? userName = null,Object? avatar = freezed,Object? country = freezed,Object? joinedAt = freezed,}) {
  return _then(CommunityMember(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,userName: null == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String,avatar: freezed == avatar ? _self.avatar : avatar // ignore: cast_nullable_to_non_nullable
as String?,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,joinedAt: freezed == joinedAt ? _self.joinedAt : joinedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [CommunityMember].
extension CommunityMemberPatterns on CommunityMember {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityMember value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityMember() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityMember value)  $default,){
final _that = this;
switch (_that) {
case _CommunityMember():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityMember value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityMember() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String userId,  String displayName,  String userName,  String? avatar,  String? country,  DateTime? joinedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunityMember() when $default != null:
return $default(_that.userId,_that.displayName,_that.userName,_that.avatar,_that.country,_that.joinedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String userId,  String displayName,  String userName,  String? avatar,  String? country,  DateTime? joinedAt)  $default,) {final _that = this;
switch (_that) {
case _CommunityMember():
return $default(_that.userId,_that.displayName,_that.userName,_that.avatar,_that.country,_that.joinedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String userId,  String displayName,  String userName,  String? avatar,  String? country,  DateTime? joinedAt)?  $default,) {final _that = this;
switch (_that) {
case _CommunityMember() when $default != null:
return $default(_that.userId,_that.displayName,_that.userName,_that.avatar,_that.country,_that.joinedAt);case _:
  return null;

}
}

}

/// @nodoc


class _CommunityMember extends CommunityMember {
  const _CommunityMember({required this.userId, required this.displayName, required this.userName, this.avatar, this.country, this.joinedAt}): super._();
  

@override final  String userId;
@override final  String displayName;
@override final  String userName;
@override final  String? avatar;
@override final  String? country;
@override final  DateTime? joinedAt;

/// Create a copy of CommunityMember
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityMemberCopyWith<_CommunityMember> get copyWith => __$CommunityMemberCopyWithImpl<_CommunityMember>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityMember&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.userName, userName) || other.userName == userName)&&(identical(other.avatar, avatar) || other.avatar == avatar)&&(identical(other.country, country) || other.country == country)&&(identical(other.joinedAt, joinedAt) || other.joinedAt == joinedAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,userId,displayName,userName,avatar,country,joinedAt);
}

@override
String toString() {
    return 'CommunityMember(userId: $userId, displayName: $displayName, userName: $userName, avatar: $avatar, country: $country, joinedAt: $joinedAt)';
}


}

/// @nodoc
abstract mixin class _$CommunityMemberCopyWith<$Res> implements $CommunityMemberCopyWith<$Res> {
  factory _$CommunityMemberCopyWith(_CommunityMember value, $Res Function(_CommunityMember) _then) = __$CommunityMemberCopyWithImpl;
@override @useResult
$Res call({
 String userId, String displayName, String userName, String? avatar, String? country, DateTime? joinedAt
});




}
/// @nodoc
class __$CommunityMemberCopyWithImpl<$Res>
    implements _$CommunityMemberCopyWith<$Res> {
  __$CommunityMemberCopyWithImpl(this._self, this._then);

  final _CommunityMember _self;
  final $Res Function(_CommunityMember) _then;

/// Create a copy of CommunityMember
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? displayName = null,Object? userName = null,Object? avatar = freezed,Object? country = freezed,Object? joinedAt = freezed,}) {
  return _then(_CommunityMember(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,userName: null == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String,avatar: freezed == avatar ? _self.avatar : avatar // ignore: cast_nullable_to_non_nullable
as String?,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,joinedAt: freezed == joinedAt ? _self.joinedAt : joinedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
