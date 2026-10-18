// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'post_dtos.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$PostDto {

 String get id; String get content; String? get type; String? get status; String? get rejectionReason; String get communityId; String? get createdAt; List<String> get images; String? get video; PostUserDto get user; PostCommunityDto? get community;@JsonKey(name: '_count') PostCountDto get count; bool get isLiked; bool get isSaved;
/// Create a copy of PostDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PostDtoCopyWith<PostDto> get copyWith => _$PostDtoCopyWithImpl<PostDto>(this as PostDto, _$identity);

  /// Serializes this PostDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as PostDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PostDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.content, _this.content) || other.content == _this.content)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.rejectionReason, _this.rejectionReason) || other.rejectionReason == _this.rejectionReason)&&(identical(other.communityId, _this.communityId) || other.communityId == _this.communityId)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&const DeepCollectionEquality().equals(other.images, _this.images)&&(identical(other.video, _this.video) || other.video == _this.video)&&(identical(other.user, _this.user) || other.user == _this.user)&&(identical(other.community, _this.community) || other.community == _this.community)&&(identical(other.count, _this.count) || other.count == _this.count)&&(identical(other.isLiked, _this.isLiked) || other.isLiked == _this.isLiked)&&(identical(other.isSaved, _this.isSaved) || other.isSaved == _this.isSaved));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as PostDto;
  return Object.hash(runtimeType,_this.id,_this.content,_this.type,_this.status,_this.rejectionReason,_this.communityId,_this.createdAt,const DeepCollectionEquality().hash(_this.images),_this.video,_this.user,_this.community,_this.count,_this.isLiked,_this.isSaved);
}

@override
String toString() {
  final _this = this as PostDto;
  return 'PostDto(id: ${_this.id}, content: ${_this.content}, type: ${_this.type}, status: ${_this.status}, rejectionReason: ${_this.rejectionReason}, communityId: ${_this.communityId}, createdAt: ${_this.createdAt}, images: ${_this.images}, video: ${_this.video}, user: ${_this.user}, community: ${_this.community}, count: ${_this.count}, isLiked: ${_this.isLiked}, isSaved: ${_this.isSaved})';
}


}

/// @nodoc
abstract mixin class $PostDtoCopyWith<$Res>  {
  factory $PostDtoCopyWith(PostDto value, $Res Function(PostDto) _then) = _$PostDtoCopyWithImpl;
@useResult
$Res call({
 String id, String content, String? type, String? status, String? rejectionReason, String communityId, String? createdAt, List<String> images, String? video, PostUserDto user, PostCommunityDto? community,@JsonKey(name: '_count') PostCountDto count, bool isLiked, bool isSaved
});


$PostUserDtoCopyWith<$Res> get user;$PostCommunityDtoCopyWith<$Res>? get community;$PostCountDtoCopyWith<$Res> get count;

}
/// @nodoc
class _$PostDtoCopyWithImpl<$Res>
    implements $PostDtoCopyWith<$Res> {
  _$PostDtoCopyWithImpl(this._self, this._then);

  final PostDto _self;
  final $Res Function(PostDto) _then;

/// Create a copy of PostDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? content = null,Object? type = freezed,Object? status = freezed,Object? rejectionReason = freezed,Object? communityId = null,Object? createdAt = freezed,Object? images = null,Object? video = freezed,Object? user = null,Object? community = freezed,Object? count = null,Object? isLiked = null,Object? isSaved = null,}) {
  return _then(PostDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,type: freezed == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String?,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String?,rejectionReason: freezed == rejectionReason ? _self.rejectionReason : rejectionReason // ignore: cast_nullable_to_non_nullable
as String?,communityId: null == communityId ? _self.communityId : communityId // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,images: null == images ? _self.images : images // ignore: cast_nullable_to_non_nullable
as List<String>,video: freezed == video ? _self.video : video // ignore: cast_nullable_to_non_nullable
as String?,user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as PostUserDto,community: freezed == community ? _self.community : community // ignore: cast_nullable_to_non_nullable
as PostCommunityDto?,count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as PostCountDto,isLiked: null == isLiked ? _self.isLiked : isLiked // ignore: cast_nullable_to_non_nullable
as bool,isSaved: null == isSaved ? _self.isSaved : isSaved // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of PostDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PostUserDtoCopyWith<$Res> get user {
  
  return $PostUserDtoCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}/// Create a copy of PostDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PostCommunityDtoCopyWith<$Res>? get community {
    if (_self.community == null) {
    return null;
  }

  return $PostCommunityDtoCopyWith<$Res>(_self.community!, (value) {
    return _then(_self.copyWith(community: value));
  });
}/// Create a copy of PostDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PostCountDtoCopyWith<$Res> get count {
  
  return $PostCountDtoCopyWith<$Res>(_self.count, (value) {
    return _then(_self.copyWith(count: value));
  });
}
}


/// Adds pattern-matching-related methods to [PostDto].
extension PostDtoPatterns on PostDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PostDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PostDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PostDto value)  $default,){
final _that = this;
switch (_that) {
case _PostDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PostDto value)?  $default,){
final _that = this;
switch (_that) {
case _PostDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String content,  String? type,  String? status,  String? rejectionReason,  String communityId,  String? createdAt,  List<String> images,  String? video,  PostUserDto user,  PostCommunityDto? community, @JsonKey(name: '_count')  PostCountDto count,  bool isLiked,  bool isSaved)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PostDto() when $default != null:
return $default(_that.id,_that.content,_that.type,_that.status,_that.rejectionReason,_that.communityId,_that.createdAt,_that.images,_that.video,_that.user,_that.community,_that.count,_that.isLiked,_that.isSaved);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String content,  String? type,  String? status,  String? rejectionReason,  String communityId,  String? createdAt,  List<String> images,  String? video,  PostUserDto user,  PostCommunityDto? community, @JsonKey(name: '_count')  PostCountDto count,  bool isLiked,  bool isSaved)  $default,) {final _that = this;
switch (_that) {
case _PostDto():
return $default(_that.id,_that.content,_that.type,_that.status,_that.rejectionReason,_that.communityId,_that.createdAt,_that.images,_that.video,_that.user,_that.community,_that.count,_that.isLiked,_that.isSaved);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String content,  String? type,  String? status,  String? rejectionReason,  String communityId,  String? createdAt,  List<String> images,  String? video,  PostUserDto user,  PostCommunityDto? community, @JsonKey(name: '_count')  PostCountDto count,  bool isLiked,  bool isSaved)?  $default,) {final _that = this;
switch (_that) {
case _PostDto() when $default != null:
return $default(_that.id,_that.content,_that.type,_that.status,_that.rejectionReason,_that.communityId,_that.createdAt,_that.images,_that.video,_that.user,_that.community,_that.count,_that.isLiked,_that.isSaved);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PostDto extends PostDto {
  const _PostDto({required this.id, this.content = '', this.type, this.status, this.rejectionReason, required this.communityId, this.createdAt,  List<String> images = const [], this.video, required this.user, this.community, @JsonKey(name: '_count') this.count = const PostCountDto(), this.isLiked = false, this.isSaved = false}): _images = images,super._();
  factory _PostDto.fromJson(Map<String, dynamic> json) => _$PostDtoFromJson(json);

@override final  String id;
@override@JsonKey() final  String content;
@override final  String? type;
@override final  String? status;
@override final  String? rejectionReason;
@override final  String communityId;
@override final  String? createdAt;
 final  List<String> _images;
@override@JsonKey() List<String> get images {
  if (_images is EqualUnmodifiableListView) return _images;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_images);
}

@override final  String? video;
@override final  PostUserDto user;
@override final  PostCommunityDto? community;
@override@JsonKey(name: '_count') final  PostCountDto count;
@override@JsonKey() final  bool isLiked;
@override@JsonKey() final  bool isSaved;

/// Create a copy of PostDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PostDtoCopyWith<_PostDto> get copyWith => __$PostDtoCopyWithImpl<_PostDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PostDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PostDto&&(identical(other.id, id) || other.id == id)&&(identical(other.content, content) || other.content == content)&&(identical(other.type, type) || other.type == type)&&(identical(other.status, status) || other.status == status)&&(identical(other.rejectionReason, rejectionReason) || other.rejectionReason == rejectionReason)&&(identical(other.communityId, communityId) || other.communityId == communityId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&const DeepCollectionEquality().equals(other.images, _images)&&(identical(other.video, video) || other.video == video)&&(identical(other.user, user) || other.user == user)&&(identical(other.community, community) || other.community == community)&&(identical(other.count, count) || other.count == count)&&(identical(other.isLiked, isLiked) || other.isLiked == isLiked)&&(identical(other.isSaved, isSaved) || other.isSaved == isSaved));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,content,type,status,rejectionReason,communityId,createdAt,const DeepCollectionEquality().hash(_images),video,user,community,count,isLiked,isSaved);
}

@override
String toString() {
    return 'PostDto(id: $id, content: $content, type: $type, status: $status, rejectionReason: $rejectionReason, communityId: $communityId, createdAt: $createdAt, images: $images, video: $video, user: $user, community: $community, count: $count, isLiked: $isLiked, isSaved: $isSaved)';
}


}

/// @nodoc
abstract mixin class _$PostDtoCopyWith<$Res> implements $PostDtoCopyWith<$Res> {
  factory _$PostDtoCopyWith(_PostDto value, $Res Function(_PostDto) _then) = __$PostDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String content, String? type, String? status, String? rejectionReason, String communityId, String? createdAt, List<String> images, String? video, PostUserDto user, PostCommunityDto? community,@JsonKey(name: '_count') PostCountDto count, bool isLiked, bool isSaved
});


@override $PostUserDtoCopyWith<$Res> get user;@override $PostCommunityDtoCopyWith<$Res>? get community;@override $PostCountDtoCopyWith<$Res> get count;

}
/// @nodoc
class __$PostDtoCopyWithImpl<$Res>
    implements _$PostDtoCopyWith<$Res> {
  __$PostDtoCopyWithImpl(this._self, this._then);

  final _PostDto _self;
  final $Res Function(_PostDto) _then;

/// Create a copy of PostDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? content = null,Object? type = freezed,Object? status = freezed,Object? rejectionReason = freezed,Object? communityId = null,Object? createdAt = freezed,Object? images = null,Object? video = freezed,Object? user = null,Object? community = freezed,Object? count = null,Object? isLiked = null,Object? isSaved = null,}) {
  return _then(_PostDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,type: freezed == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String?,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String?,rejectionReason: freezed == rejectionReason ? _self.rejectionReason : rejectionReason // ignore: cast_nullable_to_non_nullable
as String?,communityId: null == communityId ? _self.communityId : communityId // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,images: null == images ? _self._images : images // ignore: cast_nullable_to_non_nullable
as List<String>,video: freezed == video ? _self.video : video // ignore: cast_nullable_to_non_nullable
as String?,user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as PostUserDto,community: freezed == community ? _self.community : community // ignore: cast_nullable_to_non_nullable
as PostCommunityDto?,count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as PostCountDto,isLiked: null == isLiked ? _self.isLiked : isLiked // ignore: cast_nullable_to_non_nullable
as bool,isSaved: null == isSaved ? _self.isSaved : isSaved // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of PostDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PostUserDtoCopyWith<$Res> get user {
  
  return $PostUserDtoCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}/// Create a copy of PostDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PostCommunityDtoCopyWith<$Res>? get community {
    if (_self.community == null) {
    return null;
  }

  return $PostCommunityDtoCopyWith<$Res>(_self.community!, (value) {
    return _then(_self.copyWith(community: value));
  });
}/// Create a copy of PostDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PostCountDtoCopyWith<$Res> get count {
  
  return $PostCountDtoCopyWith<$Res>(_self.count, (value) {
    return _then(_self.copyWith(count: value));
  });
}
}


/// @nodoc
mixin _$PostUserDto {

 String get id; String get userName; String get displayName; String? get avatar; bool get isTrusted;
/// Create a copy of PostUserDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PostUserDtoCopyWith<PostUserDto> get copyWith => _$PostUserDtoCopyWithImpl<PostUserDto>(this as PostUserDto, _$identity);

  /// Serializes this PostUserDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as PostUserDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PostUserDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.userName, _this.userName) || other.userName == _this.userName)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.avatar, _this.avatar) || other.avatar == _this.avatar)&&(identical(other.isTrusted, _this.isTrusted) || other.isTrusted == _this.isTrusted));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as PostUserDto;
  return Object.hash(runtimeType,_this.id,_this.userName,_this.displayName,_this.avatar,_this.isTrusted);
}

@override
String toString() {
  final _this = this as PostUserDto;
  return 'PostUserDto(id: ${_this.id}, userName: ${_this.userName}, displayName: ${_this.displayName}, avatar: ${_this.avatar}, isTrusted: ${_this.isTrusted})';
}


}

/// @nodoc
abstract mixin class $PostUserDtoCopyWith<$Res>  {
  factory $PostUserDtoCopyWith(PostUserDto value, $Res Function(PostUserDto) _then) = _$PostUserDtoCopyWithImpl;
@useResult
$Res call({
 String id, String userName, String displayName, String? avatar, bool isTrusted
});




}
/// @nodoc
class _$PostUserDtoCopyWithImpl<$Res>
    implements $PostUserDtoCopyWith<$Res> {
  _$PostUserDtoCopyWithImpl(this._self, this._then);

  final PostUserDto _self;
  final $Res Function(PostUserDto) _then;

/// Create a copy of PostUserDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? userName = null,Object? displayName = null,Object? avatar = freezed,Object? isTrusted = null,}) {
  return _then(PostUserDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,userName: null == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatar: freezed == avatar ? _self.avatar : avatar // ignore: cast_nullable_to_non_nullable
as String?,isTrusted: null == isTrusted ? _self.isTrusted : isTrusted // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [PostUserDto].
extension PostUserDtoPatterns on PostUserDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PostUserDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PostUserDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PostUserDto value)  $default,){
final _that = this;
switch (_that) {
case _PostUserDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PostUserDto value)?  $default,){
final _that = this;
switch (_that) {
case _PostUserDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String userName,  String displayName,  String? avatar,  bool isTrusted)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PostUserDto() when $default != null:
return $default(_that.id,_that.userName,_that.displayName,_that.avatar,_that.isTrusted);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String userName,  String displayName,  String? avatar,  bool isTrusted)  $default,) {final _that = this;
switch (_that) {
case _PostUserDto():
return $default(_that.id,_that.userName,_that.displayName,_that.avatar,_that.isTrusted);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String userName,  String displayName,  String? avatar,  bool isTrusted)?  $default,) {final _that = this;
switch (_that) {
case _PostUserDto() when $default != null:
return $default(_that.id,_that.userName,_that.displayName,_that.avatar,_that.isTrusted);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PostUserDto extends PostUserDto {
  const _PostUserDto({required this.id, this.userName = '', this.displayName = '', this.avatar, this.isTrusted = false}): super._();
  factory _PostUserDto.fromJson(Map<String, dynamic> json) => _$PostUserDtoFromJson(json);

@override final  String id;
@override@JsonKey() final  String userName;
@override@JsonKey() final  String displayName;
@override final  String? avatar;
@override@JsonKey() final  bool isTrusted;

/// Create a copy of PostUserDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PostUserDtoCopyWith<_PostUserDto> get copyWith => __$PostUserDtoCopyWithImpl<_PostUserDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PostUserDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PostUserDto&&(identical(other.id, id) || other.id == id)&&(identical(other.userName, userName) || other.userName == userName)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatar, avatar) || other.avatar == avatar)&&(identical(other.isTrusted, isTrusted) || other.isTrusted == isTrusted));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,userName,displayName,avatar,isTrusted);
}

@override
String toString() {
    return 'PostUserDto(id: $id, userName: $userName, displayName: $displayName, avatar: $avatar, isTrusted: $isTrusted)';
}


}

/// @nodoc
abstract mixin class _$PostUserDtoCopyWith<$Res> implements $PostUserDtoCopyWith<$Res> {
  factory _$PostUserDtoCopyWith(_PostUserDto value, $Res Function(_PostUserDto) _then) = __$PostUserDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String userName, String displayName, String? avatar, bool isTrusted
});




}
/// @nodoc
class __$PostUserDtoCopyWithImpl<$Res>
    implements _$PostUserDtoCopyWith<$Res> {
  __$PostUserDtoCopyWithImpl(this._self, this._then);

  final _PostUserDto _self;
  final $Res Function(_PostUserDto) _then;

/// Create a copy of PostUserDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? userName = null,Object? displayName = null,Object? avatar = freezed,Object? isTrusted = null,}) {
  return _then(_PostUserDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,userName: null == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatar: freezed == avatar ? _self.avatar : avatar // ignore: cast_nullable_to_non_nullable
as String?,isTrusted: null == isTrusted ? _self.isTrusted : isTrusted // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$PostCommunityDto {

 String? get id; String? get name; String? get image;
/// Create a copy of PostCommunityDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PostCommunityDtoCopyWith<PostCommunityDto> get copyWith => _$PostCommunityDtoCopyWithImpl<PostCommunityDto>(this as PostCommunityDto, _$identity);

  /// Serializes this PostCommunityDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as PostCommunityDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PostCommunityDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.image, _this.image) || other.image == _this.image));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as PostCommunityDto;
  return Object.hash(runtimeType,_this.id,_this.name,_this.image);
}

@override
String toString() {
  final _this = this as PostCommunityDto;
  return 'PostCommunityDto(id: ${_this.id}, name: ${_this.name}, image: ${_this.image})';
}


}

/// @nodoc
abstract mixin class $PostCommunityDtoCopyWith<$Res>  {
  factory $PostCommunityDtoCopyWith(PostCommunityDto value, $Res Function(PostCommunityDto) _then) = _$PostCommunityDtoCopyWithImpl;
@useResult
$Res call({
 String? id, String? name, String? image
});




}
/// @nodoc
class _$PostCommunityDtoCopyWithImpl<$Res>
    implements $PostCommunityDtoCopyWith<$Res> {
  _$PostCommunityDtoCopyWithImpl(this._self, this._then);

  final PostCommunityDto _self;
  final $Res Function(PostCommunityDto) _then;

/// Create a copy of PostCommunityDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? name = freezed,Object? image = freezed,}) {
  return _then(PostCommunityDto(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,image: freezed == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [PostCommunityDto].
extension PostCommunityDtoPatterns on PostCommunityDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PostCommunityDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PostCommunityDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PostCommunityDto value)  $default,){
final _that = this;
switch (_that) {
case _PostCommunityDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PostCommunityDto value)?  $default,){
final _that = this;
switch (_that) {
case _PostCommunityDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id,  String? name,  String? image)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PostCommunityDto() when $default != null:
return $default(_that.id,_that.name,_that.image);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id,  String? name,  String? image)  $default,) {final _that = this;
switch (_that) {
case _PostCommunityDto():
return $default(_that.id,_that.name,_that.image);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id,  String? name,  String? image)?  $default,) {final _that = this;
switch (_that) {
case _PostCommunityDto() when $default != null:
return $default(_that.id,_that.name,_that.image);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PostCommunityDto implements PostCommunityDto {
  const _PostCommunityDto({this.id, this.name, this.image});
  factory _PostCommunityDto.fromJson(Map<String, dynamic> json) => _$PostCommunityDtoFromJson(json);

@override final  String? id;
@override final  String? name;
@override final  String? image;

/// Create a copy of PostCommunityDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PostCommunityDtoCopyWith<_PostCommunityDto> get copyWith => __$PostCommunityDtoCopyWithImpl<_PostCommunityDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PostCommunityDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PostCommunityDto&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.image, image) || other.image == image));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,image);
}

@override
String toString() {
    return 'PostCommunityDto(id: $id, name: $name, image: $image)';
}


}

/// @nodoc
abstract mixin class _$PostCommunityDtoCopyWith<$Res> implements $PostCommunityDtoCopyWith<$Res> {
  factory _$PostCommunityDtoCopyWith(_PostCommunityDto value, $Res Function(_PostCommunityDto) _then) = __$PostCommunityDtoCopyWithImpl;
@override @useResult
$Res call({
 String? id, String? name, String? image
});




}
/// @nodoc
class __$PostCommunityDtoCopyWithImpl<$Res>
    implements _$PostCommunityDtoCopyWith<$Res> {
  __$PostCommunityDtoCopyWithImpl(this._self, this._then);

  final _PostCommunityDto _self;
  final $Res Function(_PostCommunityDto) _then;

/// Create a copy of PostCommunityDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? name = freezed,Object? image = freezed,}) {
  return _then(_PostCommunityDto(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,image: freezed == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$PostCountDto {

 int get comments; int get likes;
/// Create a copy of PostCountDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PostCountDtoCopyWith<PostCountDto> get copyWith => _$PostCountDtoCopyWithImpl<PostCountDto>(this as PostCountDto, _$identity);

  /// Serializes this PostCountDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as PostCountDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PostCountDto&&(identical(other.comments, _this.comments) || other.comments == _this.comments)&&(identical(other.likes, _this.likes) || other.likes == _this.likes));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as PostCountDto;
  return Object.hash(runtimeType,_this.comments,_this.likes);
}

@override
String toString() {
  final _this = this as PostCountDto;
  return 'PostCountDto(comments: ${_this.comments}, likes: ${_this.likes})';
}


}

/// @nodoc
abstract mixin class $PostCountDtoCopyWith<$Res>  {
  factory $PostCountDtoCopyWith(PostCountDto value, $Res Function(PostCountDto) _then) = _$PostCountDtoCopyWithImpl;
@useResult
$Res call({
 int comments, int likes
});




}
/// @nodoc
class _$PostCountDtoCopyWithImpl<$Res>
    implements $PostCountDtoCopyWith<$Res> {
  _$PostCountDtoCopyWithImpl(this._self, this._then);

  final PostCountDto _self;
  final $Res Function(PostCountDto) _then;

/// Create a copy of PostCountDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? comments = null,Object? likes = null,}) {
  return _then(PostCountDto(
comments: null == comments ? _self.comments : comments // ignore: cast_nullable_to_non_nullable
as int,likes: null == likes ? _self.likes : likes // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [PostCountDto].
extension PostCountDtoPatterns on PostCountDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PostCountDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PostCountDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PostCountDto value)  $default,){
final _that = this;
switch (_that) {
case _PostCountDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PostCountDto value)?  $default,){
final _that = this;
switch (_that) {
case _PostCountDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int comments,  int likes)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PostCountDto() when $default != null:
return $default(_that.comments,_that.likes);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int comments,  int likes)  $default,) {final _that = this;
switch (_that) {
case _PostCountDto():
return $default(_that.comments,_that.likes);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int comments,  int likes)?  $default,) {final _that = this;
switch (_that) {
case _PostCountDto() when $default != null:
return $default(_that.comments,_that.likes);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PostCountDto implements PostCountDto {
  const _PostCountDto({this.comments = 0, this.likes = 0});
  factory _PostCountDto.fromJson(Map<String, dynamic> json) => _$PostCountDtoFromJson(json);

@override@JsonKey() final  int comments;
@override@JsonKey() final  int likes;

/// Create a copy of PostCountDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PostCountDtoCopyWith<_PostCountDto> get copyWith => __$PostCountDtoCopyWithImpl<_PostCountDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PostCountDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PostCountDto&&(identical(other.comments, comments) || other.comments == comments)&&(identical(other.likes, likes) || other.likes == likes));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,comments,likes);
}

@override
String toString() {
    return 'PostCountDto(comments: $comments, likes: $likes)';
}


}

/// @nodoc
abstract mixin class _$PostCountDtoCopyWith<$Res> implements $PostCountDtoCopyWith<$Res> {
  factory _$PostCountDtoCopyWith(_PostCountDto value, $Res Function(_PostCountDto) _then) = __$PostCountDtoCopyWithImpl;
@override @useResult
$Res call({
 int comments, int likes
});




}
/// @nodoc
class __$PostCountDtoCopyWithImpl<$Res>
    implements _$PostCountDtoCopyWith<$Res> {
  __$PostCountDtoCopyWithImpl(this._self, this._then);

  final _PostCountDto _self;
  final $Res Function(_PostCountDto) _then;

/// Create a copy of PostCountDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? comments = null,Object? likes = null,}) {
  return _then(_PostCountDto(
comments: null == comments ? _self.comments : comments // ignore: cast_nullable_to_non_nullable
as int,likes: null == likes ? _self.likes : likes // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$CommentDto {

 String get id; String get content; String? get createdAt; PostUserDto? get user;
/// Create a copy of CommentDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommentDtoCopyWith<CommentDto> get copyWith => _$CommentDtoCopyWithImpl<CommentDto>(this as CommentDto, _$identity);

  /// Serializes this CommentDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CommentDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommentDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.content, _this.content) || other.content == _this.content)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.user, _this.user) || other.user == _this.user));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CommentDto;
  return Object.hash(runtimeType,_this.id,_this.content,_this.createdAt,_this.user);
}

@override
String toString() {
  final _this = this as CommentDto;
  return 'CommentDto(id: ${_this.id}, content: ${_this.content}, createdAt: ${_this.createdAt}, user: ${_this.user})';
}


}

/// @nodoc
abstract mixin class $CommentDtoCopyWith<$Res>  {
  factory $CommentDtoCopyWith(CommentDto value, $Res Function(CommentDto) _then) = _$CommentDtoCopyWithImpl;
@useResult
$Res call({
 String id, String content, String? createdAt, PostUserDto? user
});


$PostUserDtoCopyWith<$Res>? get user;

}
/// @nodoc
class _$CommentDtoCopyWithImpl<$Res>
    implements $CommentDtoCopyWith<$Res> {
  _$CommentDtoCopyWithImpl(this._self, this._then);

  final CommentDto _self;
  final $Res Function(CommentDto) _then;

/// Create a copy of CommentDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? content = null,Object? createdAt = freezed,Object? user = freezed,}) {
  return _then(CommentDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,user: freezed == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as PostUserDto?,
  ));
}
/// Create a copy of CommentDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PostUserDtoCopyWith<$Res>? get user {
    if (_self.user == null) {
    return null;
  }

  return $PostUserDtoCopyWith<$Res>(_self.user!, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}


/// Adds pattern-matching-related methods to [CommentDto].
extension CommentDtoPatterns on CommentDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommentDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommentDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommentDto value)  $default,){
final _that = this;
switch (_that) {
case _CommentDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommentDto value)?  $default,){
final _that = this;
switch (_that) {
case _CommentDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String content,  String? createdAt,  PostUserDto? user)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommentDto() when $default != null:
return $default(_that.id,_that.content,_that.createdAt,_that.user);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String content,  String? createdAt,  PostUserDto? user)  $default,) {final _that = this;
switch (_that) {
case _CommentDto():
return $default(_that.id,_that.content,_that.createdAt,_that.user);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String content,  String? createdAt,  PostUserDto? user)?  $default,) {final _that = this;
switch (_that) {
case _CommentDto() when $default != null:
return $default(_that.id,_that.content,_that.createdAt,_that.user);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommentDto extends CommentDto {
  const _CommentDto({required this.id, this.content = '', this.createdAt, this.user}): super._();
  factory _CommentDto.fromJson(Map<String, dynamic> json) => _$CommentDtoFromJson(json);

@override final  String id;
@override@JsonKey() final  String content;
@override final  String? createdAt;
@override final  PostUserDto? user;

/// Create a copy of CommentDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommentDtoCopyWith<_CommentDto> get copyWith => __$CommentDtoCopyWithImpl<_CommentDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommentDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommentDto&&(identical(other.id, id) || other.id == id)&&(identical(other.content, content) || other.content == content)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.user, user) || other.user == user));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,content,createdAt,user);
}

@override
String toString() {
    return 'CommentDto(id: $id, content: $content, createdAt: $createdAt, user: $user)';
}


}

/// @nodoc
abstract mixin class _$CommentDtoCopyWith<$Res> implements $CommentDtoCopyWith<$Res> {
  factory _$CommentDtoCopyWith(_CommentDto value, $Res Function(_CommentDto) _then) = __$CommentDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String content, String? createdAt, PostUserDto? user
});


@override $PostUserDtoCopyWith<$Res>? get user;

}
/// @nodoc
class __$CommentDtoCopyWithImpl<$Res>
    implements _$CommentDtoCopyWith<$Res> {
  __$CommentDtoCopyWithImpl(this._self, this._then);

  final _CommentDto _self;
  final $Res Function(_CommentDto) _then;

/// Create a copy of CommentDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? content = null,Object? createdAt = freezed,Object? user = freezed,}) {
  return _then(_CommentDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,user: freezed == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as PostUserDto?,
  ));
}

/// Create a copy of CommentDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PostUserDtoCopyWith<$Res>? get user {
    if (_self.user == null) {
    return null;
  }

  return $PostUserDtoCopyWith<$Res>(_self.user!, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}

// dart format on
