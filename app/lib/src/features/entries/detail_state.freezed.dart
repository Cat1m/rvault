// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'detail_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$DetailState {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is DetailState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'DetailState()';
}


}

/// @nodoc
class $DetailStateCopyWith<$Res>  {
$DetailStateCopyWith(DetailState _, $Res Function(DetailState) __);
}


/// Adds pattern-matching-related methods to [DetailState].
extension DetailStatePatterns on DetailState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( DetailLoading value)?  loading,TResult Function( DetailMissing value)?  missing,TResult Function( DetailLoaded value)?  loaded,required TResult orElse(),}){
final _that = this;
switch (_that) {
case DetailLoading() when loading != null:
return loading(_that);case DetailMissing() when missing != null:
return missing(_that);case DetailLoaded() when loaded != null:
return loaded(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( DetailLoading value)  loading,required TResult Function( DetailMissing value)  missing,required TResult Function( DetailLoaded value)  loaded,}){
final _that = this;
switch (_that) {
case DetailLoading():
return loading(_that);case DetailMissing():
return missing(_that);case DetailLoaded():
return loaded(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( DetailLoading value)?  loading,TResult? Function( DetailMissing value)?  missing,TResult? Function( DetailLoaded value)?  loaded,}){
final _that = this;
switch (_that) {
case DetailLoading() when loading != null:
return loading(_that);case DetailMissing() when missing != null:
return missing(_that);case DetailLoaded() when loaded != null:
return loaded(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  loading,TResult Function()?  missing,TResult Function( EntryDetail detail,  String? password,  String? notes,  TotpNow? totp,  Map<String, String> fields,  List<HistoryItem>? history)?  loaded,required TResult orElse(),}) {final _that = this;
switch (_that) {
case DetailLoading() when loading != null:
return loading();case DetailMissing() when missing != null:
return missing();case DetailLoaded() when loaded != null:
return loaded(_that.detail,_that.password,_that.notes,_that.totp,_that.fields,_that.history);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  loading,required TResult Function()  missing,required TResult Function( EntryDetail detail,  String? password,  String? notes,  TotpNow? totp,  Map<String, String> fields,  List<HistoryItem>? history)  loaded,}) {final _that = this;
switch (_that) {
case DetailLoading():
return loading();case DetailMissing():
return missing();case DetailLoaded():
return loaded(_that.detail,_that.password,_that.notes,_that.totp,_that.fields,_that.history);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  loading,TResult? Function()?  missing,TResult? Function( EntryDetail detail,  String? password,  String? notes,  TotpNow? totp,  Map<String, String> fields,  List<HistoryItem>? history)?  loaded,}) {final _that = this;
switch (_that) {
case DetailLoading() when loading != null:
return loading();case DetailMissing() when missing != null:
return missing();case DetailLoaded() when loaded != null:
return loaded(_that.detail,_that.password,_that.notes,_that.totp,_that.fields,_that.history);case _:
  return null;

}
}

}

/// @nodoc


class DetailLoading implements DetailState {
  const DetailLoading();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is DetailLoading);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'DetailState.loading()';
}


}




/// @nodoc


class DetailMissing implements DetailState {
  const DetailMissing();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is DetailMissing);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'DetailState.missing()';
}


}




/// @nodoc


class DetailLoaded implements DetailState {
  const DetailLoaded({required this.detail, this.password, this.notes, this.totp,  Map<String, String> fields = const {},  List<HistoryItem>? history}): _fields = fields,_history = history;
  

 final  EntryDetail detail;
 final  String? password;
 final  String? notes;
 final  TotpNow? totp;
 final  Map<String, String> _fields;
@JsonKey() Map<String, String> get fields {
  if (_fields is EqualUnmodifiableMapView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_fields);
}

 final  List<HistoryItem>? _history;
 List<HistoryItem>? get history {
  final value = _history;
  if (value == null) return null;
  if (_history is EqualUnmodifiableListView) return _history;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}


/// Create a copy of DetailState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DetailLoadedCopyWith<DetailLoaded> get copyWith => _$DetailLoadedCopyWithImpl<DetailLoaded>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is DetailLoaded&&(identical(other.detail, detail) || other.detail == detail)&&(identical(other.password, password) || other.password == password)&&(identical(other.notes, notes) || other.notes == notes)&&(identical(other.totp, totp) || other.totp == totp)&&const DeepCollectionEquality().equals(other.fields, _fields)&&const DeepCollectionEquality().equals(other.history, _history));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail,password,notes,totp,const DeepCollectionEquality().hash(_fields),const DeepCollectionEquality().hash(_history));
}

@override
String toString() {
    return 'DetailState.loaded(detail: $detail, password: $password, notes: $notes, totp: $totp, fields: $fields, history: $history)';
}


}

/// @nodoc
abstract mixin class $DetailLoadedCopyWith<$Res> implements $DetailStateCopyWith<$Res> {
  factory $DetailLoadedCopyWith(DetailLoaded value, $Res Function(DetailLoaded) _then) = _$DetailLoadedCopyWithImpl;
@useResult
$Res call({
 EntryDetail detail, String? password, String? notes, TotpNow? totp, Map<String, String> fields, List<HistoryItem>? history
});




}
/// @nodoc
class _$DetailLoadedCopyWithImpl<$Res>
    implements $DetailLoadedCopyWith<$Res> {
  _$DetailLoadedCopyWithImpl(this._self, this._then);

  final DetailLoaded _self;
  final $Res Function(DetailLoaded) _then;

/// Create a copy of DetailState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,Object? password = freezed,Object? notes = freezed,Object? totp = freezed,Object? fields = null,Object? history = freezed,}) {
  return _then(DetailLoaded(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as EntryDetail,password: freezed == password ? _self.password : password // ignore: cast_nullable_to_non_nullable
as String?,notes: freezed == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as String?,totp: freezed == totp ? _self.totp : totp // ignore: cast_nullable_to_non_nullable
as TotpNow?,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, String>,history: freezed == history ? _self._history : history // ignore: cast_nullable_to_non_nullable
as List<HistoryItem>?,
  ));
}


}

// dart format on
