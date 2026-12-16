import '../../../l10n/app_localizations.dart';
import 'session_state.dart';
import 'vault_repository.dart';

extension SessionMessages on AppLocalizations {
  String sessionError(SessionError error) => switch (error) {
    SessionError.wrongPassword => errorWrongPassword,
    SessionError.unsupportedVersion => errorUnsupportedVersion,
    SessionError.notAVault => errorNotAVault,
    SessionError.cloudUnreachable => errorCloudUnreachable,
    SessionError.biometricsChanged => errorBiometricsChanged,
    SessionError.biometricsLockout => errorBiometricsLockout,
    SessionError.unknown => errorUnknown,
  };

  String cloudProblem(CloudProblem problem) => switch (problem) {
    CloudProblem.unreachable => cloudUnreachable,
    CloudProblem.permissionLost => cloudPermissionLost,
    CloudProblem.incompatible => cloudIncompatible,
    CloudProblem.uploadFailed => cloudUploadFailed,
  };
}
