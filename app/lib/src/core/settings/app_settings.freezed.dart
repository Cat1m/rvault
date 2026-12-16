// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'app_settings.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AppSettings {

 Duration get backgroundLimit; Duration get idleLimit; Duration get clipboardClear; Duration get passwordEvery; Locale get locale;
/// Create a copy of AppSettings
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppSettingsCopyWith<AppSettings> get copyWith => _$AppSettingsCopyWithImpl<AppSettings>(this as AppSettings, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AppSettings;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppSettings&&(identical(other.backgroundLimit, _this.backgroundLimit) || other.backgroundLimit == _this.backgroundLimit)&&(identical(other.idleLimit, _this.idleLimit) || other.idleLimit == _this.idleLimit)&&(identical(other.clipboardClear, _this.clipboardClear) || other.clipboardClear == _this.clipboardClear)&&(identical(other.passwordEvery, _this.passwordEvery) || other.passwordEvery == _this.passwordEvery)&&(identical(other.locale, _this.locale) || other.locale == _this.locale));
}


@override
int get hashCode {
  final _this = this as AppSettings;
  return Object.hash(runtimeType,_this.backgroundLimit,_this.idleLimit,_this.clipboardClear,_this.passwordEvery,_this.locale);
}

@override
String toString() {
  final _this = this as AppSettings;
  return 'AppSettings(backgroundLimit: ${_this.backgroundLimit}, idleLimit: ${_this.idleLimit}, clipboardClear: ${_this.clipboardClear}, passwordEvery: ${_this.passwordEvery}, locale: ${_this.locale})';
}


}

/// @nodoc
abstract mixin class $AppSettingsCopyWith<$Res>  {
  factory $AppSettingsCopyWith(AppSettings value, $Res Function(AppSettings) _then) = _$AppSettingsCopyWithImpl;
@useResult
$Res call({
 Duration backgroundLimit, Duration idleLimit, Duration clipboardClear, Duration passwordEvery, Locale locale
});




}
/// @nodoc
class _$AppSettingsCopyWithImpl<$Res>
    implements $AppSettingsCopyWith<$Res> {
  _$AppSettingsCopyWithImpl(this._self, this._then);

  final AppSettings _self;
  final $Res Function(AppSettings) _then;

/// Create a copy of AppSettings
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? backgroundLimit = null,Object? idleLimit = null,Object? clipboardClear = null,Object? passwordEvery = null,Object? locale = null,}) {
  return _then(AppSettings(
backgroundLimit: null == backgroundLimit ? _self.backgroundLimit : backgroundLimit // ignore: cast_nullable_to_non_nullable
as Duration,idleLimit: null == idleLimit ? _self.idleLimit : idleLimit // ignore: cast_nullable_to_non_nullable
as Duration,clipboardClear: null == clipboardClear ? _self.clipboardClear : clipboardClear // ignore: cast_nullable_to_non_nullable
as Duration,passwordEvery: null == passwordEvery ? _self.passwordEvery : passwordEvery // ignore: cast_nullable_to_non_nullable
as Duration,locale: null == locale ? _self.locale : locale // ignore: cast_nullable_to_non_nullable
as Locale,
  ));
}

}


/// Adds pattern-matching-related methods to [AppSettings].
extension AppSettingsPatterns on AppSettings {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AppSettings value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AppSettings() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AppSettings value)  $default,){
final _that = this;
switch (_that) {
case _AppSettings():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AppSettings value)?  $default,){
final _that = this;
switch (_that) {
case _AppSettings() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Duration backgroundLimit,  Duration idleLimit,  Duration clipboardClear,  Duration passwordEvery,  Locale locale)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AppSettings() when $default != null:
return $default(_that.backgroundLimit,_that.idleLimit,_that.clipboardClear,_that.passwordEvery,_that.locale);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Duration backgroundLimit,  Duration idleLimit,  Duration clipboardClear,  Duration passwordEvery,  Locale locale)  $default,) {final _that = this;
switch (_that) {
case _AppSettings():
return $default(_that.backgroundLimit,_that.idleLimit,_that.clipboardClear,_that.passwordEvery,_that.locale);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Duration backgroundLimit,  Duration idleLimit,  Duration clipboardClear,  Duration passwordEvery,  Locale locale)?  $default,) {final _that = this;
switch (_that) {
case _AppSettings() when $default != null:
return $default(_that.backgroundLimit,_that.idleLimit,_that.clipboardClear,_that.passwordEvery,_that.locale);case _:
  return null;

}
}

}

/// @nodoc


class _AppSettings implements AppSettings {
  const _AppSettings({this.backgroundLimit = const Duration(seconds: 30), this.idleLimit = const Duration(minutes: 5), this.clipboardClear = const Duration(seconds: 30), this.passwordEvery = const Duration(days: 14), this.locale = const Locale('vi')});
  

@override@JsonKey() final  Duration backgroundLimit;
@override@JsonKey() final  Duration idleLimit;
@override@JsonKey() final  Duration clipboardClear;
@override@JsonKey() final  Duration passwordEvery;
@override@JsonKey() final  Locale locale;

/// Create a copy of AppSettings
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AppSettingsCopyWith<_AppSettings> get copyWith => __$AppSettingsCopyWithImpl<_AppSettings>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AppSettings&&(identical(other.backgroundLimit, backgroundLimit) || other.backgroundLimit == backgroundLimit)&&(identical(other.idleLimit, idleLimit) || other.idleLimit == idleLimit)&&(identical(other.clipboardClear, clipboardClear) || other.clipboardClear == clipboardClear)&&(identical(other.passwordEvery, passwordEvery) || other.passwordEvery == passwordEvery)&&(identical(other.locale, locale) || other.locale == locale));
}


@override
int get hashCode {
    return Object.hash(runtimeType,backgroundLimit,idleLimit,clipboardClear,passwordEvery,locale);
}

@override
String toString() {
    return 'AppSettings(backgroundLimit: $backgroundLimit, idleLimit: $idleLimit, clipboardClear: $clipboardClear, passwordEvery: $passwordEvery, locale: $locale)';
}


}

/// @nodoc
abstract mixin class _$AppSettingsCopyWith<$Res> implements $AppSettingsCopyWith<$Res> {
  factory _$AppSettingsCopyWith(_AppSettings value, $Res Function(_AppSettings) _then) = __$AppSettingsCopyWithImpl;
@override @useResult
$Res call({
 Duration backgroundLimit, Duration idleLimit, Duration clipboardClear, Duration passwordEvery, Locale locale
});




}
/// @nodoc
class __$AppSettingsCopyWithImpl<$Res>
    implements _$AppSettingsCopyWith<$Res> {
  __$AppSettingsCopyWithImpl(this._self, this._then);

  final _AppSettings _self;
  final $Res Function(_AppSettings) _then;

/// Create a copy of AppSettings
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? backgroundLimit = null,Object? idleLimit = null,Object? clipboardClear = null,Object? passwordEvery = null,Object? locale = null,}) {
  return _then(_AppSettings(
backgroundLimit: null == backgroundLimit ? _self.backgroundLimit : backgroundLimit // ignore: cast_nullable_to_non_nullable
as Duration,idleLimit: null == idleLimit ? _self.idleLimit : idleLimit // ignore: cast_nullable_to_non_nullable
as Duration,clipboardClear: null == clipboardClear ? _self.clipboardClear : clipboardClear // ignore: cast_nullable_to_non_nullable
as Duration,passwordEvery: null == passwordEvery ? _self.passwordEvery : passwordEvery // ignore: cast_nullable_to_non_nullable
as Duration,locale: null == locale ? _self.locale : locale // ignore: cast_nullable_to_non_nullable
as Locale,
  ));
}


}

// dart format on
