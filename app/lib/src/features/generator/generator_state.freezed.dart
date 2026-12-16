// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'generator_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$GeneratorState {

 GeneratorMode get mode; int get length; bool get symbols; int get words; String get value; double get entropyBits;
/// Create a copy of GeneratorState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GeneratorStateCopyWith<GeneratorState> get copyWith => _$GeneratorStateCopyWithImpl<GeneratorState>(this as GeneratorState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as GeneratorState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GeneratorState&&(identical(other.mode, _this.mode) || other.mode == _this.mode)&&(identical(other.length, _this.length) || other.length == _this.length)&&(identical(other.symbols, _this.symbols) || other.symbols == _this.symbols)&&(identical(other.words, _this.words) || other.words == _this.words)&&(identical(other.value, _this.value) || other.value == _this.value)&&(identical(other.entropyBits, _this.entropyBits) || other.entropyBits == _this.entropyBits));
}


@override
int get hashCode {
  final _this = this as GeneratorState;
  return Object.hash(runtimeType,_this.mode,_this.length,_this.symbols,_this.words,_this.value,_this.entropyBits);
}

@override
String toString() {
  final _this = this as GeneratorState;
  return 'GeneratorState(mode: ${_this.mode}, length: ${_this.length}, symbols: ${_this.symbols}, words: ${_this.words}, value: ${_this.value}, entropyBits: ${_this.entropyBits})';
}


}

/// @nodoc
abstract mixin class $GeneratorStateCopyWith<$Res>  {
  factory $GeneratorStateCopyWith(GeneratorState value, $Res Function(GeneratorState) _then) = _$GeneratorStateCopyWithImpl;
@useResult
$Res call({
 GeneratorMode mode, int length, bool symbols, int words, String value, double entropyBits
});




}
/// @nodoc
class _$GeneratorStateCopyWithImpl<$Res>
    implements $GeneratorStateCopyWith<$Res> {
  _$GeneratorStateCopyWithImpl(this._self, this._then);

  final GeneratorState _self;
  final $Res Function(GeneratorState) _then;

/// Create a copy of GeneratorState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? mode = null,Object? length = null,Object? symbols = null,Object? words = null,Object? value = null,Object? entropyBits = null,}) {
  return _then(GeneratorState(
mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as GeneratorMode,length: null == length ? _self.length : length // ignore: cast_nullable_to_non_nullable
as int,symbols: null == symbols ? _self.symbols : symbols // ignore: cast_nullable_to_non_nullable
as bool,words: null == words ? _self.words : words // ignore: cast_nullable_to_non_nullable
as int,value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as String,entropyBits: null == entropyBits ? _self.entropyBits : entropyBits // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [GeneratorState].
extension GeneratorStatePatterns on GeneratorState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GeneratorState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GeneratorState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GeneratorState value)  $default,){
final _that = this;
switch (_that) {
case _GeneratorState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GeneratorState value)?  $default,){
final _that = this;
switch (_that) {
case _GeneratorState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( GeneratorMode mode,  int length,  bool symbols,  int words,  String value,  double entropyBits)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GeneratorState() when $default != null:
return $default(_that.mode,_that.length,_that.symbols,_that.words,_that.value,_that.entropyBits);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( GeneratorMode mode,  int length,  bool symbols,  int words,  String value,  double entropyBits)  $default,) {final _that = this;
switch (_that) {
case _GeneratorState():
return $default(_that.mode,_that.length,_that.symbols,_that.words,_that.value,_that.entropyBits);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( GeneratorMode mode,  int length,  bool symbols,  int words,  String value,  double entropyBits)?  $default,) {final _that = this;
switch (_that) {
case _GeneratorState() when $default != null:
return $default(_that.mode,_that.length,_that.symbols,_that.words,_that.value,_that.entropyBits);case _:
  return null;

}
}

}

/// @nodoc


class _GeneratorState implements GeneratorState {
  const _GeneratorState({this.mode = GeneratorMode.password, this.length = 20, this.symbols = true, this.words = 5, this.value = '', this.entropyBits = 0.0});
  

@override@JsonKey() final  GeneratorMode mode;
@override@JsonKey() final  int length;
@override@JsonKey() final  bool symbols;
@override@JsonKey() final  int words;
@override@JsonKey() final  String value;
@override@JsonKey() final  double entropyBits;

/// Create a copy of GeneratorState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GeneratorStateCopyWith<_GeneratorState> get copyWith => __$GeneratorStateCopyWithImpl<_GeneratorState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GeneratorState&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.length, length) || other.length == length)&&(identical(other.symbols, symbols) || other.symbols == symbols)&&(identical(other.words, words) || other.words == words)&&(identical(other.value, value) || other.value == value)&&(identical(other.entropyBits, entropyBits) || other.entropyBits == entropyBits));
}


@override
int get hashCode {
    return Object.hash(runtimeType,mode,length,symbols,words,value,entropyBits);
}

@override
String toString() {
    return 'GeneratorState(mode: $mode, length: $length, symbols: $symbols, words: $words, value: $value, entropyBits: $entropyBits)';
}


}

/// @nodoc
abstract mixin class _$GeneratorStateCopyWith<$Res> implements $GeneratorStateCopyWith<$Res> {
  factory _$GeneratorStateCopyWith(_GeneratorState value, $Res Function(_GeneratorState) _then) = __$GeneratorStateCopyWithImpl;
@override @useResult
$Res call({
 GeneratorMode mode, int length, bool symbols, int words, String value, double entropyBits
});




}
/// @nodoc
class __$GeneratorStateCopyWithImpl<$Res>
    implements _$GeneratorStateCopyWith<$Res> {
  __$GeneratorStateCopyWithImpl(this._self, this._then);

  final _GeneratorState _self;
  final $Res Function(_GeneratorState) _then;

/// Create a copy of GeneratorState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? mode = null,Object? length = null,Object? symbols = null,Object? words = null,Object? value = null,Object? entropyBits = null,}) {
  return _then(_GeneratorState(
mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as GeneratorMode,length: null == length ? _self.length : length // ignore: cast_nullable_to_non_nullable
as int,symbols: null == symbols ? _self.symbols : symbols // ignore: cast_nullable_to_non_nullable
as bool,words: null == words ? _self.words : words // ignore: cast_nullable_to_non_nullable
as int,value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as String,entropyBits: null == entropyBits ? _self.entropyBits : entropyBits // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

// dart format on
