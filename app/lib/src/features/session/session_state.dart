import 'package:freezed_annotation/freezed_annotation.dart';

import '../../rust/api/vault.dart';
import 'vault_repository.dart';

part 'session_state.freezed.dart';

enum SessionError {
  wrongPassword,
  unsupportedVersion,
  notAVault,
  cloudUnreachable,
  biometricsChanged,
  biometricsLockout,
  unknown,
}

@freezed
sealed class SessionState with _$SessionState {
  const factory SessionState.loading() = SessionLoading;
  const factory SessionState.noVault({SessionError? error}) = SessionNoVault;
  const factory SessionState.locked({
    required String vaultName,
    @Default(false) bool biometrics,
    SessionError? error,
  }) = SessionLocked;
  const factory SessionState.unlocking() = SessionUnlocking;
  const factory SessionState.unlocked({
    required VaultSession session,
    CloudProblem? problem,
    @Default(false) bool offerBiometrics,
    @Default(0) int revision,
    @Default(0) int merged,
  }) = SessionUnlocked;
}
