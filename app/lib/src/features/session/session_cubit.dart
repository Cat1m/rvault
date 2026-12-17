import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/native/biometric_store.dart';
import '../../core/settings/settings_cubit.dart';
import '../../core/native/native_channel.dart';
import '../../rust/api/types.dart';
import 'lock_policy.dart';
import 'session_state.dart';
import 'vault_repository.dart';

class SessionCubit extends Cubit<SessionState> {
  SessionCubit(
    this.repository,
    this.biometrics,
    this.settings, {
    this.now = DateTime.now,
  }) : super(const SessionState.loading());

  final VaultRepository repository;
  final BiometricStore biometrics;
  final SettingsCubit settings;
  final DateTime Function() now;

  LockPolicy get policy => LockPolicy(
    backgroundLimit: settings.state.backgroundLimit,
    idleLimit: settings.state.idleLimit,
    passwordEvery: settings.state.passwordEvery,
  );

  Future<void> start() async {
    if (await repository.document() == null) {
      emit(const SessionState.noVault());
    } else {
      await _locked();
    }
  }

  Future<void> create(String password) => _opening(() async {
    final opened = await repository.create(password);
    if (opened == null) return start();
    await repository.markPassword(now());
    await _unlocked(opened, offerBiometrics: true);
  });

  Future<void> pickExisting() async {
    try {
      if (!await repository.pick()) return;
      await biometrics.clear();
      await _locked();
    } on Exception catch (e) {
      emit(SessionState.noVault(error: _errorOf(e)));
    }
  }

  Future<void> unlock(String password) => _opening(() async {
    final opened = await repository.unlockWithPassword(password);
    await repository.markPassword(now());
    await _unlocked(opened, offerBiometrics: true);
  });

  Future<void> unlockWithBiometrics({
    required String title,
    required String cancel,
  }) => _opening(() async {
    final key = await biometrics.load(title: title, cancel: cancel);
    try {
      await _unlocked(await repository.unlockWithKey(key));
    } finally {
      key.fillRange(0, key.length, 0);
    }
  });

  Future<void> enableBiometrics({
    required String title,
    required String cancel,
  }) async {
    final current = state;
    if (current is! SessionUnlocked) return;
    final key = await current.session.vaultKey();
    try {
      await biometrics.save(key, title: title, cancel: cancel);
    } on NativeError {
      return;
    } finally {
      key.fillRange(0, key.length, 0);
    }
    dismissBiometrics();
  }

  void dismissBiometrics() {
    if (state case final SessionUnlocked current) {
      emit(current.copyWith(offerBiometrics: false));
    }
  }

  late DateTime lastInput = now();

  void touch() => lastInput = now();

  Future<void> persist() async {
    final current = state;
    if (current is! SessionUnlocked) return;
    _report(await repository.save(current.session));
  }

  Future<bool> checkPassword(String password) async {
    final current = state;
    if (current is! SessionUnlocked) return false;
    return current.session.checkPassword(password: password);
  }

  Future<CloudProblem?> changePassword(String newPassword) async {
    final current = state;
    if (current is! SessionUnlocked) return null;
    final problem = await repository.changePassword(
      current.session,
      newPassword,
    );
    await repository.markPassword(now());
    _report(problem);
    return problem;
  }

  /// Null when the user cancels the file picker.
  Future<int?> mergeAnother() async {
    final current = state;
    if (current is! SessionUnlocked) return null;
    final outcome = await repository.mergeCopy(current.session);
    if (outcome == null) return null;
    if (outcome.changed > 0) _report(outcome.problem);
    return outcome.changed;
  }

  Future<void> restoreBackup(String path) async {
    final current = state;
    if (current is! SessionUnlocked) return;
    _report(await repository.restoreBackup(current.session, path));
  }

  void _report(CloudProblem? problem) {
    if (state case final SessionUnlocked latest) {
      emit(latest.copyWith(problem: problem));
    }
  }

  bool _syncing = false;

  Future<void> refresh() async {
    final current = state;
    if (current is! SessionUnlocked || _syncing) return;
    _syncing = true;
    try {
      _afterSync(await repository.sync(current.session));
    } finally {
      _syncing = false;
    }
  }

  Future<void> relink() async {
    final current = state;
    if (current is! SessionUnlocked) return;
    final result = await repository.relink(current.session);
    if (result != null) _afterSync(result);
  }

  void dismissMerged() {
    if (state case final SessionUnlocked current) {
      emit(current.copyWith(merged: 0));
    }
  }

  void _afterSync(SyncResult result) {
    if (state case final SessionUnlocked latest) {
      final changed = result.changed > 0;
      emit(
        latest.copyWith(
          problem: result.problem,
          revision: changed ? latest.revision + 1 : latest.revision,
          merged: changed ? result.changed : latest.merged,
        ),
      );
    }
  }

  Future<void> lock() async {
    if (state case SessionUnlocked(:final session)) {
      await _locked();
      session.dispose();
    }
  }

  Future<void> forget() async {
    await repository.forget();
    await biometrics.clear();
    emit(const SessionState.noVault());
  }

  Future<void> _opening(Future<void> Function() action) async {
    if (state is SessionUnlocking) return;
    emit(const SessionState.unlocking());
    try {
      await action();
    } on Exception catch (e) {
      if (await repository.document() == null) {
        emit(SessionState.noVault(error: _errorOf(e)));
      } else {
        await _locked(error: _errorOf(e));
      }
    }
  }

  Future<void> _locked({SessionError? error}) async {
    final document = await repository.document();
    final fresh = !policy.needsPassword(
      lastPassword: await repository.lastPassword(),
      now: now(),
    );
    emit(
      SessionState.locked(
        vaultName: document?.name ?? '',
        biometrics: fresh && await biometrics.hasKey(),
        error: error,
      ),
    );
  }

  Future<void> _unlocked(Opened opened, {bool offerBiometrics = false}) async {
    final offer =
        offerBiometrics &&
        await biometrics.status() == BiometricStatus.available &&
        !await biometrics.hasKey();
    emit(
      SessionState.unlocked(
        session: opened.session,
        problem: opened.problem,
        offerBiometrics: offer,
      ),
    );
  }

  SessionError? _errorOf(Exception e) => switch (e) {
    BridgeError(kind: ErrorKind.wrongPasswordOrCorrupted) =>
      SessionError.wrongPassword,
    BridgeError(kind: ErrorKind.unsupportedVersion) =>
      SessionError.unsupportedVersion,
    BridgeError(kind: ErrorKind.invalidInput) => SessionError.notAVault,
    CloudUnreachable() => SessionError.cloudUnreachable,
    NativeError(kind: NativeErrorKind.cancelled) => null,
    NativeError(kind: NativeErrorKind.keyInvalidated) =>
      SessionError.biometricsChanged,
    NativeError(kind: NativeErrorKind.lockout) =>
      SessionError.biometricsLockout,
    _ => SessionError.unknown,
  };
}
