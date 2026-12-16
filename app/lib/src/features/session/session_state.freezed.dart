// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'session_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$SessionState {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'SessionState()';
}


}

/// @nodoc
class $SessionStateCopyWith<$Res>  {
$SessionStateCopyWith(SessionState _, $Res Function(SessionState) __);
}


/// Adds pattern-matching-related methods to [SessionState].
extension SessionStatePatterns on SessionState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( SessionLoading value)?  loading,TResult Function( SessionNoVault value)?  noVault,TResult Function( SessionLocked value)?  locked,TResult Function( SessionUnlocking value)?  unlocking,TResult Function( SessionUnlocked value)?  unlocked,required TResult orElse(),}){
final _that = this;
switch (_that) {
case SessionLoading() when loading != null:
return loading(_that);case SessionNoVault() when noVault != null:
return noVault(_that);case SessionLocked() when locked != null:
return locked(_that);case SessionUnlocking() when unlocking != null:
return unlocking(_that);case SessionUnlocked() when unlocked != null:
return unlocked(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( SessionLoading value)  loading,required TResult Function( SessionNoVault value)  noVault,required TResult Function( SessionLocked value)  locked,required TResult Function( SessionUnlocking value)  unlocking,required TResult Function( SessionUnlocked value)  unlocked,}){
final _that = this;
switch (_that) {
case SessionLoading():
return loading(_that);case SessionNoVault():
return noVault(_that);case SessionLocked():
return locked(_that);case SessionUnlocking():
return unlocking(_that);case SessionUnlocked():
return unlocked(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( SessionLoading value)?  loading,TResult? Function( SessionNoVault value)?  noVault,TResult? Function( SessionLocked value)?  locked,TResult? Function( SessionUnlocking value)?  unlocking,TResult? Function( SessionUnlocked value)?  unlocked,}){
final _that = this;
switch (_that) {
case SessionLoading() when loading != null:
return loading(_that);case SessionNoVault() when noVault != null:
return noVault(_that);case SessionLocked() when locked != null:
return locked(_that);case SessionUnlocking() when unlocking != null:
return unlocking(_that);case SessionUnlocked() when unlocked != null:
return unlocked(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  loading,TResult Function( SessionError? error)?  noVault,TResult Function( String vaultName,  bool biometrics,  SessionError? error)?  locked,TResult Function()?  unlocking,TResult Function( VaultSession session,  CloudProblem? problem,  bool offerBiometrics,  int revision,  int merged)?  unlocked,required TResult orElse(),}) {final _that = this;
switch (_that) {
case SessionLoading() when loading != null:
return loading();case SessionNoVault() when noVault != null:
return noVault(_that.error);case SessionLocked() when locked != null:
return locked(_that.vaultName,_that.biometrics,_that.error);case SessionUnlocking() when unlocking != null:
return unlocking();case SessionUnlocked() when unlocked != null:
return unlocked(_that.session,_that.problem,_that.offerBiometrics,_that.revision,_that.merged);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  loading,required TResult Function( SessionError? error)  noVault,required TResult Function( String vaultName,  bool biometrics,  SessionError? error)  locked,required TResult Function()  unlocking,required TResult Function( VaultSession session,  CloudProblem? problem,  bool offerBiometrics,  int revision,  int merged)  unlocked,}) {final _that = this;
switch (_that) {
case SessionLoading():
return loading();case SessionNoVault():
return noVault(_that.error);case SessionLocked():
return locked(_that.vaultName,_that.biometrics,_that.error);case SessionUnlocking():
return unlocking();case SessionUnlocked():
return unlocked(_that.session,_that.problem,_that.offerBiometrics,_that.revision,_that.merged);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  loading,TResult? Function( SessionError? error)?  noVault,TResult? Function( String vaultName,  bool biometrics,  SessionError? error)?  locked,TResult? Function()?  unlocking,TResult? Function( VaultSession session,  CloudProblem? problem,  bool offerBiometrics,  int revision,  int merged)?  unlocked,}) {final _that = this;
switch (_that) {
case SessionLoading() when loading != null:
return loading();case SessionNoVault() when noVault != null:
return noVault(_that.error);case SessionLocked() when locked != null:
return locked(_that.vaultName,_that.biometrics,_that.error);case SessionUnlocking() when unlocking != null:
return unlocking();case SessionUnlocked() when unlocked != null:
return unlocked(_that.session,_that.problem,_that.offerBiometrics,_that.revision,_that.merged);case _:
  return null;

}
}

}

/// @nodoc


class SessionLoading implements SessionState {
  const SessionLoading();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionLoading);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'SessionState.loading()';
}


}




/// @nodoc


class SessionNoVault implements SessionState {
  const SessionNoVault({this.error});
  

 final  SessionError? error;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SessionNoVaultCopyWith<SessionNoVault> get copyWith => _$SessionNoVaultCopyWithImpl<SessionNoVault>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionNoVault&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode {
    return Object.hash(runtimeType,error);
}

@override
String toString() {
    return 'SessionState.noVault(error: $error)';
}


}

/// @nodoc
abstract mixin class $SessionNoVaultCopyWith<$Res> implements $SessionStateCopyWith<$Res> {
  factory $SessionNoVaultCopyWith(SessionNoVault value, $Res Function(SessionNoVault) _then) = _$SessionNoVaultCopyWithImpl;
@useResult
$Res call({
 SessionError? error
});




}
/// @nodoc
class _$SessionNoVaultCopyWithImpl<$Res>
    implements $SessionNoVaultCopyWith<$Res> {
  _$SessionNoVaultCopyWithImpl(this._self, this._then);

  final SessionNoVault _self;
  final $Res Function(SessionNoVault) _then;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? error = freezed,}) {
  return _then(SessionNoVault(
error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as SessionError?,
  ));
}


}

/// @nodoc


class SessionLocked implements SessionState {
  const SessionLocked({required this.vaultName, this.biometrics = false, this.error});
  

 final  String vaultName;
@JsonKey() final  bool biometrics;
 final  SessionError? error;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SessionLockedCopyWith<SessionLocked> get copyWith => _$SessionLockedCopyWithImpl<SessionLocked>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionLocked&&(identical(other.vaultName, vaultName) || other.vaultName == vaultName)&&(identical(other.biometrics, biometrics) || other.biometrics == biometrics)&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode {
    return Object.hash(runtimeType,vaultName,biometrics,error);
}

@override
String toString() {
    return 'SessionState.locked(vaultName: $vaultName, biometrics: $biometrics, error: $error)';
}


}

/// @nodoc
abstract mixin class $SessionLockedCopyWith<$Res> implements $SessionStateCopyWith<$Res> {
  factory $SessionLockedCopyWith(SessionLocked value, $Res Function(SessionLocked) _then) = _$SessionLockedCopyWithImpl;
@useResult
$Res call({
 String vaultName, bool biometrics, SessionError? error
});




}
/// @nodoc
class _$SessionLockedCopyWithImpl<$Res>
    implements $SessionLockedCopyWith<$Res> {
  _$SessionLockedCopyWithImpl(this._self, this._then);

  final SessionLocked _self;
  final $Res Function(SessionLocked) _then;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? vaultName = null,Object? biometrics = null,Object? error = freezed,}) {
  return _then(SessionLocked(
vaultName: null == vaultName ? _self.vaultName : vaultName // ignore: cast_nullable_to_non_nullable
as String,biometrics: null == biometrics ? _self.biometrics : biometrics // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as SessionError?,
  ));
}


}

/// @nodoc


class SessionUnlocking implements SessionState {
  const SessionUnlocking();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionUnlocking);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'SessionState.unlocking()';
}


}




/// @nodoc


class SessionUnlocked implements SessionState {
  const SessionUnlocked({required this.session, this.problem, this.offerBiometrics = false, this.revision = 0, this.merged = 0});
  

 final  VaultSession session;
 final  CloudProblem? problem;
@JsonKey() final  bool offerBiometrics;
@JsonKey() final  int revision;
@JsonKey() final  int merged;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SessionUnlockedCopyWith<SessionUnlocked> get copyWith => _$SessionUnlockedCopyWithImpl<SessionUnlocked>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionUnlocked&&(identical(other.session, session) || other.session == session)&&(identical(other.problem, problem) || other.problem == problem)&&(identical(other.offerBiometrics, offerBiometrics) || other.offerBiometrics == offerBiometrics)&&(identical(other.revision, revision) || other.revision == revision)&&(identical(other.merged, merged) || other.merged == merged));
}


@override
int get hashCode {
    return Object.hash(runtimeType,session,problem,offerBiometrics,revision,merged);
}

@override
String toString() {
    return 'SessionState.unlocked(session: $session, problem: $problem, offerBiometrics: $offerBiometrics, revision: $revision, merged: $merged)';
}


}

/// @nodoc
abstract mixin class $SessionUnlockedCopyWith<$Res> implements $SessionStateCopyWith<$Res> {
  factory $SessionUnlockedCopyWith(SessionUnlocked value, $Res Function(SessionUnlocked) _then) = _$SessionUnlockedCopyWithImpl;
@useResult
$Res call({
 VaultSession session, CloudProblem? problem, bool offerBiometrics, int revision, int merged
});




}
/// @nodoc
class _$SessionUnlockedCopyWithImpl<$Res>
    implements $SessionUnlockedCopyWith<$Res> {
  _$SessionUnlockedCopyWithImpl(this._self, this._then);

  final SessionUnlocked _self;
  final $Res Function(SessionUnlocked) _then;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? session = null,Object? problem = freezed,Object? offerBiometrics = null,Object? revision = null,Object? merged = null,}) {
  return _then(SessionUnlocked(
session: null == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as VaultSession,problem: freezed == problem ? _self.problem : problem // ignore: cast_nullable_to_non_nullable
as CloudProblem?,offerBiometrics: null == offerBiometrics ? _self.offerBiometrics : offerBiometrics // ignore: cast_nullable_to_non_nullable
as bool,revision: null == revision ? _self.revision : revision // ignore: cast_nullable_to_non_nullable
as int,merged: null == merged ? _self.merged : merged // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
