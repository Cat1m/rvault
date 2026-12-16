// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'editor_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$EditorState {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is EditorState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'EditorState()';
}


}

/// @nodoc
class $EditorStateCopyWith<$Res>  {
$EditorStateCopyWith(EditorState _, $Res Function(EditorState) __);
}


/// Adds pattern-matching-related methods to [EditorState].
extension EditorStatePatterns on EditorState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( EditorIdle value)?  idle,TResult Function( EditorSaving value)?  saving,TResult Function( EditorSaved value)?  saved,TResult Function( EditorFailed value)?  failed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case EditorIdle() when idle != null:
return idle(_that);case EditorSaving() when saving != null:
return saving(_that);case EditorSaved() when saved != null:
return saved(_that);case EditorFailed() when failed != null:
return failed(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( EditorIdle value)  idle,required TResult Function( EditorSaving value)  saving,required TResult Function( EditorSaved value)  saved,required TResult Function( EditorFailed value)  failed,}){
final _that = this;
switch (_that) {
case EditorIdle():
return idle(_that);case EditorSaving():
return saving(_that);case EditorSaved():
return saved(_that);case EditorFailed():
return failed(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( EditorIdle value)?  idle,TResult? Function( EditorSaving value)?  saving,TResult? Function( EditorSaved value)?  saved,TResult? Function( EditorFailed value)?  failed,}){
final _that = this;
switch (_that) {
case EditorIdle() when idle != null:
return idle(_that);case EditorSaving() when saving != null:
return saving(_that);case EditorSaved() when saved != null:
return saved(_that);case EditorFailed() when failed != null:
return failed(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  idle,TResult Function()?  saving,TResult Function()?  saved,TResult Function( EditorError error)?  failed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case EditorIdle() when idle != null:
return idle();case EditorSaving() when saving != null:
return saving();case EditorSaved() when saved != null:
return saved();case EditorFailed() when failed != null:
return failed(_that.error);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  idle,required TResult Function()  saving,required TResult Function()  saved,required TResult Function( EditorError error)  failed,}) {final _that = this;
switch (_that) {
case EditorIdle():
return idle();case EditorSaving():
return saving();case EditorSaved():
return saved();case EditorFailed():
return failed(_that.error);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  idle,TResult? Function()?  saving,TResult? Function()?  saved,TResult? Function( EditorError error)?  failed,}) {final _that = this;
switch (_that) {
case EditorIdle() when idle != null:
return idle();case EditorSaving() when saving != null:
return saving();case EditorSaved() when saved != null:
return saved();case EditorFailed() when failed != null:
return failed(_that.error);case _:
  return null;

}
}

}

/// @nodoc


class EditorIdle implements EditorState {
  const EditorIdle();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is EditorIdle);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'EditorState.idle()';
}


}




/// @nodoc


class EditorSaving implements EditorState {
  const EditorSaving();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is EditorSaving);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'EditorState.saving()';
}


}




/// @nodoc


class EditorSaved implements EditorState {
  const EditorSaved();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is EditorSaved);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'EditorState.saved()';
}


}




/// @nodoc


class EditorFailed implements EditorState {
  const EditorFailed(this.error);
  

 final  EditorError error;

/// Create a copy of EditorState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EditorFailedCopyWith<EditorFailed> get copyWith => _$EditorFailedCopyWithImpl<EditorFailed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is EditorFailed&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode {
    return Object.hash(runtimeType,error);
}

@override
String toString() {
    return 'EditorState.failed(error: $error)';
}


}

/// @nodoc
abstract mixin class $EditorFailedCopyWith<$Res> implements $EditorStateCopyWith<$Res> {
  factory $EditorFailedCopyWith(EditorFailed value, $Res Function(EditorFailed) _then) = _$EditorFailedCopyWithImpl;
@useResult
$Res call({
 EditorError error
});




}
/// @nodoc
class _$EditorFailedCopyWithImpl<$Res>
    implements $EditorFailedCopyWith<$Res> {
  _$EditorFailedCopyWithImpl(this._self, this._then);

  final EditorFailed _self;
  final $Res Function(EditorFailed) _then;

/// Create a copy of EditorState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? error = null,}) {
  return _then(EditorFailed(
null == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as EditorError,
  ));
}


}

// dart format on
