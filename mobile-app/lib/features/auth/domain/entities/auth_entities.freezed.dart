// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'auth_entities.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Country {

 int get id; String get name; String get iso2; String get dialCode; String get flagEmoji;
/// Create a copy of Country
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CountryCopyWith<Country> get copyWith => _$CountryCopyWithImpl<Country>(this as Country, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Country;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Country&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.iso2, _this.iso2) || other.iso2 == _this.iso2)&&(identical(other.dialCode, _this.dialCode) || other.dialCode == _this.dialCode)&&(identical(other.flagEmoji, _this.flagEmoji) || other.flagEmoji == _this.flagEmoji));
}


@override
int get hashCode {
  final _this = this as Country;
  return Object.hash(runtimeType,_this.id,_this.name,_this.iso2,_this.dialCode,_this.flagEmoji);
}

@override
String toString() {
  final _this = this as Country;
  return 'Country(id: ${_this.id}, name: ${_this.name}, iso2: ${_this.iso2}, dialCode: ${_this.dialCode}, flagEmoji: ${_this.flagEmoji})';
}


}

/// @nodoc
abstract mixin class $CountryCopyWith<$Res>  {
  factory $CountryCopyWith(Country value, $Res Function(Country) _then) = _$CountryCopyWithImpl;
@useResult
$Res call({
 int id, String name, String iso2, String dialCode, String flagEmoji
});




}
/// @nodoc
class _$CountryCopyWithImpl<$Res>
    implements $CountryCopyWith<$Res> {
  _$CountryCopyWithImpl(this._self, this._then);

  final Country _self;
  final $Res Function(Country) _then;

/// Create a copy of Country
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? iso2 = null,Object? dialCode = null,Object? flagEmoji = null,}) {
  return _then(Country(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,iso2: null == iso2 ? _self.iso2 : iso2 // ignore: cast_nullable_to_non_nullable
as String,dialCode: null == dialCode ? _self.dialCode : dialCode // ignore: cast_nullable_to_non_nullable
as String,flagEmoji: null == flagEmoji ? _self.flagEmoji : flagEmoji // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [Country].
extension CountryPatterns on Country {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Country value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Country() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Country value)  $default,){
final _that = this;
switch (_that) {
case _Country():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Country value)?  $default,){
final _that = this;
switch (_that) {
case _Country() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  String name,  String iso2,  String dialCode,  String flagEmoji)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Country() when $default != null:
return $default(_that.id,_that.name,_that.iso2,_that.dialCode,_that.flagEmoji);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  String name,  String iso2,  String dialCode,  String flagEmoji)  $default,) {final _that = this;
switch (_that) {
case _Country():
return $default(_that.id,_that.name,_that.iso2,_that.dialCode,_that.flagEmoji);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  String name,  String iso2,  String dialCode,  String flagEmoji)?  $default,) {final _that = this;
switch (_that) {
case _Country() when $default != null:
return $default(_that.id,_that.name,_that.iso2,_that.dialCode,_that.flagEmoji);case _:
  return null;

}
}

}

/// @nodoc


class _Country implements Country {
  const _Country({required this.id, required this.name, required this.iso2, required this.dialCode, required this.flagEmoji});
  

@override final  int id;
@override final  String name;
@override final  String iso2;
@override final  String dialCode;
@override final  String flagEmoji;

/// Create a copy of Country
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CountryCopyWith<_Country> get copyWith => __$CountryCopyWithImpl<_Country>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Country&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.iso2, iso2) || other.iso2 == iso2)&&(identical(other.dialCode, dialCode) || other.dialCode == dialCode)&&(identical(other.flagEmoji, flagEmoji) || other.flagEmoji == flagEmoji));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,iso2,dialCode,flagEmoji);
}

@override
String toString() {
    return 'Country(id: $id, name: $name, iso2: $iso2, dialCode: $dialCode, flagEmoji: $flagEmoji)';
}


}

/// @nodoc
abstract mixin class _$CountryCopyWith<$Res> implements $CountryCopyWith<$Res> {
  factory _$CountryCopyWith(_Country value, $Res Function(_Country) _then) = __$CountryCopyWithImpl;
@override @useResult
$Res call({
 int id, String name, String iso2, String dialCode, String flagEmoji
});




}
/// @nodoc
class __$CountryCopyWithImpl<$Res>
    implements _$CountryCopyWith<$Res> {
  __$CountryCopyWithImpl(this._self, this._then);

  final _Country _self;
  final $Res Function(_Country) _then;

/// Create a copy of Country
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? iso2 = null,Object? dialCode = null,Object? flagEmoji = null,}) {
  return _then(_Country(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,iso2: null == iso2 ? _self.iso2 : iso2 // ignore: cast_nullable_to_non_nullable
as String,dialCode: null == dialCode ? _self.dialCode : dialCode // ignore: cast_nullable_to_non_nullable
as String,flagEmoji: null == flagEmoji ? _self.flagEmoji : flagEmoji // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$OtpDispatch {

 String get message;/// Only present when the backend runs in development mode or has no
/// SMS/WhatsApp provider configured — lets you test without a real SMS.
 String? get devOtp;
/// Create a copy of OtpDispatch
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OtpDispatchCopyWith<OtpDispatch> get copyWith => _$OtpDispatchCopyWithImpl<OtpDispatch>(this as OtpDispatch, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as OtpDispatch;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OtpDispatch&&(identical(other.message, _this.message) || other.message == _this.message)&&(identical(other.devOtp, _this.devOtp) || other.devOtp == _this.devOtp));
}


@override
int get hashCode {
  final _this = this as OtpDispatch;
  return Object.hash(runtimeType,_this.message,_this.devOtp);
}

@override
String toString() {
  final _this = this as OtpDispatch;
  return 'OtpDispatch(message: ${_this.message}, devOtp: ${_this.devOtp})';
}


}

/// @nodoc
abstract mixin class $OtpDispatchCopyWith<$Res>  {
  factory $OtpDispatchCopyWith(OtpDispatch value, $Res Function(OtpDispatch) _then) = _$OtpDispatchCopyWithImpl;
@useResult
$Res call({
 String message, String? devOtp
});




}
/// @nodoc
class _$OtpDispatchCopyWithImpl<$Res>
    implements $OtpDispatchCopyWith<$Res> {
  _$OtpDispatchCopyWithImpl(this._self, this._then);

  final OtpDispatch _self;
  final $Res Function(OtpDispatch) _then;

/// Create a copy of OtpDispatch
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? message = null,Object? devOtp = freezed,}) {
  return _then(OtpDispatch(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,devOtp: freezed == devOtp ? _self.devOtp : devOtp // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [OtpDispatch].
extension OtpDispatchPatterns on OtpDispatch {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OtpDispatch value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OtpDispatch() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OtpDispatch value)  $default,){
final _that = this;
switch (_that) {
case _OtpDispatch():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OtpDispatch value)?  $default,){
final _that = this;
switch (_that) {
case _OtpDispatch() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String message,  String? devOtp)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OtpDispatch() when $default != null:
return $default(_that.message,_that.devOtp);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String message,  String? devOtp)  $default,) {final _that = this;
switch (_that) {
case _OtpDispatch():
return $default(_that.message,_that.devOtp);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String message,  String? devOtp)?  $default,) {final _that = this;
switch (_that) {
case _OtpDispatch() when $default != null:
return $default(_that.message,_that.devOtp);case _:
  return null;

}
}

}

/// @nodoc


class _OtpDispatch implements OtpDispatch {
  const _OtpDispatch({required this.message, this.devOtp});
  

@override final  String message;
/// Only present when the backend runs in development mode or has no
/// SMS/WhatsApp provider configured — lets you test without a real SMS.
@override final  String? devOtp;

/// Create a copy of OtpDispatch
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OtpDispatchCopyWith<_OtpDispatch> get copyWith => __$OtpDispatchCopyWithImpl<_OtpDispatch>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OtpDispatch&&(identical(other.message, message) || other.message == message)&&(identical(other.devOtp, devOtp) || other.devOtp == devOtp));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message,devOtp);
}

@override
String toString() {
    return 'OtpDispatch(message: $message, devOtp: $devOtp)';
}


}

/// @nodoc
abstract mixin class _$OtpDispatchCopyWith<$Res> implements $OtpDispatchCopyWith<$Res> {
  factory _$OtpDispatchCopyWith(_OtpDispatch value, $Res Function(_OtpDispatch) _then) = __$OtpDispatchCopyWithImpl;
@override @useResult
$Res call({
 String message, String? devOtp
});




}
/// @nodoc
class __$OtpDispatchCopyWithImpl<$Res>
    implements _$OtpDispatchCopyWith<$Res> {
  __$OtpDispatchCopyWithImpl(this._self, this._then);

  final _OtpDispatch _self;
  final $Res Function(_OtpDispatch) _then;

/// Create a copy of OtpDispatch
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? message = null,Object? devOtp = freezed,}) {
  return _then(_OtpDispatch(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,devOtp: freezed == devOtp ? _self.devOtp : devOtp // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$UserLookup {

 bool get found; String? get dialCode; String? get countryName;
/// Create a copy of UserLookup
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UserLookupCopyWith<UserLookup> get copyWith => _$UserLookupCopyWithImpl<UserLookup>(this as UserLookup, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as UserLookup;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UserLookup&&(identical(other.found, _this.found) || other.found == _this.found)&&(identical(other.dialCode, _this.dialCode) || other.dialCode == _this.dialCode)&&(identical(other.countryName, _this.countryName) || other.countryName == _this.countryName));
}


@override
int get hashCode {
  final _this = this as UserLookup;
  return Object.hash(runtimeType,_this.found,_this.dialCode,_this.countryName);
}

@override
String toString() {
  final _this = this as UserLookup;
  return 'UserLookup(found: ${_this.found}, dialCode: ${_this.dialCode}, countryName: ${_this.countryName})';
}


}

/// @nodoc
abstract mixin class $UserLookupCopyWith<$Res>  {
  factory $UserLookupCopyWith(UserLookup value, $Res Function(UserLookup) _then) = _$UserLookupCopyWithImpl;
@useResult
$Res call({
 bool found, String? dialCode, String? countryName
});




}
/// @nodoc
class _$UserLookupCopyWithImpl<$Res>
    implements $UserLookupCopyWith<$Res> {
  _$UserLookupCopyWithImpl(this._self, this._then);

  final UserLookup _self;
  final $Res Function(UserLookup) _then;

/// Create a copy of UserLookup
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? found = null,Object? dialCode = freezed,Object? countryName = freezed,}) {
  return _then(UserLookup(
found: null == found ? _self.found : found // ignore: cast_nullable_to_non_nullable
as bool,dialCode: freezed == dialCode ? _self.dialCode : dialCode // ignore: cast_nullable_to_non_nullable
as String?,countryName: freezed == countryName ? _self.countryName : countryName // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [UserLookup].
extension UserLookupPatterns on UserLookup {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _UserLookup value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _UserLookup() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _UserLookup value)  $default,){
final _that = this;
switch (_that) {
case _UserLookup():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _UserLookup value)?  $default,){
final _that = this;
switch (_that) {
case _UserLookup() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool found,  String? dialCode,  String? countryName)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _UserLookup() when $default != null:
return $default(_that.found,_that.dialCode,_that.countryName);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool found,  String? dialCode,  String? countryName)  $default,) {final _that = this;
switch (_that) {
case _UserLookup():
return $default(_that.found,_that.dialCode,_that.countryName);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool found,  String? dialCode,  String? countryName)?  $default,) {final _that = this;
switch (_that) {
case _UserLookup() when $default != null:
return $default(_that.found,_that.dialCode,_that.countryName);case _:
  return null;

}
}

}

/// @nodoc


class _UserLookup implements UserLookup {
  const _UserLookup({required this.found, this.dialCode, this.countryName});
  

@override final  bool found;
@override final  String? dialCode;
@override final  String? countryName;

/// Create a copy of UserLookup
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UserLookupCopyWith<_UserLookup> get copyWith => __$UserLookupCopyWithImpl<_UserLookup>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _UserLookup&&(identical(other.found, found) || other.found == found)&&(identical(other.dialCode, dialCode) || other.dialCode == dialCode)&&(identical(other.countryName, countryName) || other.countryName == countryName));
}


@override
int get hashCode {
    return Object.hash(runtimeType,found,dialCode,countryName);
}

@override
String toString() {
    return 'UserLookup(found: $found, dialCode: $dialCode, countryName: $countryName)';
}


}

/// @nodoc
abstract mixin class _$UserLookupCopyWith<$Res> implements $UserLookupCopyWith<$Res> {
  factory _$UserLookupCopyWith(_UserLookup value, $Res Function(_UserLookup) _then) = __$UserLookupCopyWithImpl;
@override @useResult
$Res call({
 bool found, String? dialCode, String? countryName
});




}
/// @nodoc
class __$UserLookupCopyWithImpl<$Res>
    implements _$UserLookupCopyWith<$Res> {
  __$UserLookupCopyWithImpl(this._self, this._then);

  final _UserLookup _self;
  final $Res Function(_UserLookup) _then;

/// Create a copy of UserLookup
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? found = null,Object? dialCode = freezed,Object? countryName = freezed,}) {
  return _then(_UserLookup(
found: null == found ? _self.found : found // ignore: cast_nullable_to_non_nullable
as bool,dialCode: freezed == dialCode ? _self.dialCode : dialCode // ignore: cast_nullable_to_non_nullable
as String?,countryName: freezed == countryName ? _self.countryName : countryName // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$RegistrationData {

 String get userName; String get displayName; String get phoneNo; String get password; int get countryId; String? get email; String? get heardAbout;
/// Create a copy of RegistrationData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RegistrationDataCopyWith<RegistrationData> get copyWith => _$RegistrationDataCopyWithImpl<RegistrationData>(this as RegistrationData, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as RegistrationData;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RegistrationData&&(identical(other.userName, _this.userName) || other.userName == _this.userName)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.phoneNo, _this.phoneNo) || other.phoneNo == _this.phoneNo)&&(identical(other.password, _this.password) || other.password == _this.password)&&(identical(other.countryId, _this.countryId) || other.countryId == _this.countryId)&&(identical(other.email, _this.email) || other.email == _this.email)&&(identical(other.heardAbout, _this.heardAbout) || other.heardAbout == _this.heardAbout));
}


@override
int get hashCode {
  final _this = this as RegistrationData;
  return Object.hash(runtimeType,_this.userName,_this.displayName,_this.phoneNo,_this.password,_this.countryId,_this.email,_this.heardAbout);
}

@override
String toString() {
  final _this = this as RegistrationData;
  return 'RegistrationData(userName: ${_this.userName}, displayName: ${_this.displayName}, phoneNo: ${_this.phoneNo}, password: ${_this.password}, countryId: ${_this.countryId}, email: ${_this.email}, heardAbout: ${_this.heardAbout})';
}


}

/// @nodoc
abstract mixin class $RegistrationDataCopyWith<$Res>  {
  factory $RegistrationDataCopyWith(RegistrationData value, $Res Function(RegistrationData) _then) = _$RegistrationDataCopyWithImpl;
@useResult
$Res call({
 String userName, String displayName, String phoneNo, String password, int countryId, String? email, String? heardAbout
});




}
/// @nodoc
class _$RegistrationDataCopyWithImpl<$Res>
    implements $RegistrationDataCopyWith<$Res> {
  _$RegistrationDataCopyWithImpl(this._self, this._then);

  final RegistrationData _self;
  final $Res Function(RegistrationData) _then;

/// Create a copy of RegistrationData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userName = null,Object? displayName = null,Object? phoneNo = null,Object? password = null,Object? countryId = null,Object? email = freezed,Object? heardAbout = freezed,}) {
  return _then(RegistrationData(
userName: null == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,phoneNo: null == phoneNo ? _self.phoneNo : phoneNo // ignore: cast_nullable_to_non_nullable
as String,password: null == password ? _self.password : password // ignore: cast_nullable_to_non_nullable
as String,countryId: null == countryId ? _self.countryId : countryId // ignore: cast_nullable_to_non_nullable
as int,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,heardAbout: freezed == heardAbout ? _self.heardAbout : heardAbout // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [RegistrationData].
extension RegistrationDataPatterns on RegistrationData {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RegistrationData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RegistrationData() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RegistrationData value)  $default,){
final _that = this;
switch (_that) {
case _RegistrationData():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RegistrationData value)?  $default,){
final _that = this;
switch (_that) {
case _RegistrationData() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String userName,  String displayName,  String phoneNo,  String password,  int countryId,  String? email,  String? heardAbout)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RegistrationData() when $default != null:
return $default(_that.userName,_that.displayName,_that.phoneNo,_that.password,_that.countryId,_that.email,_that.heardAbout);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String userName,  String displayName,  String phoneNo,  String password,  int countryId,  String? email,  String? heardAbout)  $default,) {final _that = this;
switch (_that) {
case _RegistrationData():
return $default(_that.userName,_that.displayName,_that.phoneNo,_that.password,_that.countryId,_that.email,_that.heardAbout);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String userName,  String displayName,  String phoneNo,  String password,  int countryId,  String? email,  String? heardAbout)?  $default,) {final _that = this;
switch (_that) {
case _RegistrationData() when $default != null:
return $default(_that.userName,_that.displayName,_that.phoneNo,_that.password,_that.countryId,_that.email,_that.heardAbout);case _:
  return null;

}
}

}

/// @nodoc


class _RegistrationData implements RegistrationData {
  const _RegistrationData({required this.userName, required this.displayName, required this.phoneNo, required this.password, required this.countryId, this.email, this.heardAbout});
  

@override final  String userName;
@override final  String displayName;
@override final  String phoneNo;
@override final  String password;
@override final  int countryId;
@override final  String? email;
@override final  String? heardAbout;

/// Create a copy of RegistrationData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RegistrationDataCopyWith<_RegistrationData> get copyWith => __$RegistrationDataCopyWithImpl<_RegistrationData>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _RegistrationData&&(identical(other.userName, userName) || other.userName == userName)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.phoneNo, phoneNo) || other.phoneNo == phoneNo)&&(identical(other.password, password) || other.password == password)&&(identical(other.countryId, countryId) || other.countryId == countryId)&&(identical(other.email, email) || other.email == email)&&(identical(other.heardAbout, heardAbout) || other.heardAbout == heardAbout));
}


@override
int get hashCode {
    return Object.hash(runtimeType,userName,displayName,phoneNo,password,countryId,email,heardAbout);
}

@override
String toString() {
    return 'RegistrationData(userName: $userName, displayName: $displayName, phoneNo: $phoneNo, password: $password, countryId: $countryId, email: $email, heardAbout: $heardAbout)';
}


}

/// @nodoc
abstract mixin class _$RegistrationDataCopyWith<$Res> implements $RegistrationDataCopyWith<$Res> {
  factory _$RegistrationDataCopyWith(_RegistrationData value, $Res Function(_RegistrationData) _then) = __$RegistrationDataCopyWithImpl;
@override @useResult
$Res call({
 String userName, String displayName, String phoneNo, String password, int countryId, String? email, String? heardAbout
});




}
/// @nodoc
class __$RegistrationDataCopyWithImpl<$Res>
    implements _$RegistrationDataCopyWith<$Res> {
  __$RegistrationDataCopyWithImpl(this._self, this._then);

  final _RegistrationData _self;
  final $Res Function(_RegistrationData) _then;

/// Create a copy of RegistrationData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userName = null,Object? displayName = null,Object? phoneNo = null,Object? password = null,Object? countryId = null,Object? email = freezed,Object? heardAbout = freezed,}) {
  return _then(_RegistrationData(
userName: null == userName ? _self.userName : userName // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,phoneNo: null == phoneNo ? _self.phoneNo : phoneNo // ignore: cast_nullable_to_non_nullable
as String,password: null == password ? _self.password : password // ignore: cast_nullable_to_non_nullable
as String,countryId: null == countryId ? _self.countryId : countryId // ignore: cast_nullable_to_non_nullable
as int,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,heardAbout: freezed == heardAbout ? _self.heardAbout : heardAbout // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
