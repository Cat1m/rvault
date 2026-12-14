// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'entries_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$EntriesState {

 List<EntryItem> get items; List<String> get tags; String get query; String? get tag; bool get favoritesOnly; bool get loaded;
/// Create a copy of EntriesState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EntriesStateCopyWith<EntriesState> get copyWith => _$EntriesStateCopyWithImpl<EntriesState>(this as EntriesState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as EntriesState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EntriesState&&const DeepCollectionEquality().equals(other.items, _this.items)&&const DeepCollectionEquality().equals(other.tags, _this.tags)&&(identical(other.query, _this.query) || other.query == _this.query)&&(identical(other.tag, _this.tag) || other.tag == _this.tag)&&(identical(other.favoritesOnly, _this.favoritesOnly) || other.favoritesOnly == _this.favoritesOnly)&&(identical(other.loaded, _this.loaded) || other.loaded == _this.loaded));
}


@override
int get hashCode {
  final _this = this as EntriesState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.items),const DeepCollectionEquality().hash(_this.tags),_this.query,_this.tag,_this.favoritesOnly,_this.loaded);
}

@override
String toString() {
  final _this = this as EntriesState;
  return 'EntriesState(items: ${_this.items}, tags: ${_this.tags}, query: ${_this.query}, tag: ${_this.tag}, favoritesOnly: ${_this.favoritesOnly}, loaded: ${_this.loaded})';
}


}

/// @nodoc
abstract mixin class $EntriesStateCopyWith<$Res>  {
  factory $EntriesStateCopyWith(EntriesState value, $Res Function(EntriesState) _then) = _$EntriesStateCopyWithImpl;
@useResult
$Res call({
 List<EntryItem> items, List<String> tags, String query, String? tag, bool favoritesOnly, bool loaded
});




}
/// @nodoc
class _$EntriesStateCopyWithImpl<$Res>
    implements $EntriesStateCopyWith<$Res> {
  _$EntriesStateCopyWithImpl(this._self, this._then);

  final EntriesState _self;
  final $Res Function(EntriesState) _then;

/// Create a copy of EntriesState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? items = null,Object? tags = null,Object? query = null,Object? tag = freezed,Object? favoritesOnly = null,Object? loaded = null,}) {
  return _then(EntriesState(
items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<EntryItem>,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,tag: freezed == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String?,favoritesOnly: null == favoritesOnly ? _self.favoritesOnly : favoritesOnly // ignore: cast_nullable_to_non_nullable
as bool,loaded: null == loaded ? _self.loaded : loaded // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [EntriesState].
extension EntriesStatePatterns on EntriesState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _EntriesState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _EntriesState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _EntriesState value)  $default,){
final _that = this;
switch (_that) {
case _EntriesState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _EntriesState value)?  $default,){
final _that = this;
switch (_that) {
case _EntriesState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<EntryItem> items,  List<String> tags,  String query,  String? tag,  bool favoritesOnly,  bool loaded)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _EntriesState() when $default != null:
return $default(_that.items,_that.tags,_that.query,_that.tag,_that.favoritesOnly,_that.loaded);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<EntryItem> items,  List<String> tags,  String query,  String? tag,  bool favoritesOnly,  bool loaded)  $default,) {final _that = this;
switch (_that) {
case _EntriesState():
return $default(_that.items,_that.tags,_that.query,_that.tag,_that.favoritesOnly,_that.loaded);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<EntryItem> items,  List<String> tags,  String query,  String? tag,  bool favoritesOnly,  bool loaded)?  $default,) {final _that = this;
switch (_that) {
case _EntriesState() when $default != null:
return $default(_that.items,_that.tags,_that.query,_that.tag,_that.favoritesOnly,_that.loaded);case _:
  return null;

}
}

}

/// @nodoc


class _EntriesState implements EntriesState {
  const _EntriesState({ List<EntryItem> items = const [],  List<String> tags = const [], this.query = '', this.tag, this.favoritesOnly = false, this.loaded = false}): _items = items,_tags = tags;
  

 final  List<EntryItem> _items;
@override@JsonKey() List<EntryItem> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

 final  List<String> _tags;
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

@override@JsonKey() final  String query;
@override final  String? tag;
@override@JsonKey() final  bool favoritesOnly;
@override@JsonKey() final  bool loaded;

/// Create a copy of EntriesState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$EntriesStateCopyWith<_EntriesState> get copyWith => __$EntriesStateCopyWithImpl<_EntriesState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _EntriesState&&const DeepCollectionEquality().equals(other.items, _items)&&const DeepCollectionEquality().equals(other.tags, _tags)&&(identical(other.query, query) || other.query == query)&&(identical(other.tag, tag) || other.tag == tag)&&(identical(other.favoritesOnly, favoritesOnly) || other.favoritesOnly == favoritesOnly)&&(identical(other.loaded, loaded) || other.loaded == loaded));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_items),const DeepCollectionEquality().hash(_tags),query,tag,favoritesOnly,loaded);
}

@override
String toString() {
    return 'EntriesState(items: $items, tags: $tags, query: $query, tag: $tag, favoritesOnly: $favoritesOnly, loaded: $loaded)';
}


}

/// @nodoc
abstract mixin class _$EntriesStateCopyWith<$Res> implements $EntriesStateCopyWith<$Res> {
  factory _$EntriesStateCopyWith(_EntriesState value, $Res Function(_EntriesState) _then) = __$EntriesStateCopyWithImpl;
@override @useResult
$Res call({
 List<EntryItem> items, List<String> tags, String query, String? tag, bool favoritesOnly, bool loaded
});




}
/// @nodoc
class __$EntriesStateCopyWithImpl<$Res>
    implements _$EntriesStateCopyWith<$Res> {
  __$EntriesStateCopyWithImpl(this._self, this._then);

  final _EntriesState _self;
  final $Res Function(_EntriesState) _then;

/// Create a copy of EntriesState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? items = null,Object? tags = null,Object? query = null,Object? tag = freezed,Object? favoritesOnly = null,Object? loaded = null,}) {
  return _then(_EntriesState(
items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<EntryItem>,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,tag: freezed == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String?,favoritesOnly: null == favoritesOnly ? _self.favoritesOnly : favoritesOnly // ignore: cast_nullable_to_non_nullable
as bool,loaded: null == loaded ? _self.loaded : loaded // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
