// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String homeCoreVersion(String version) {
    return 'Core $version';
  }

  @override
  String homeCoreUnavailable(String error) {
    return 'Core unavailable: $error';
  }

  @override
  String get createVault => 'Create a new vault';

  @override
  String get pickVault => 'Choose an existing vault file';

  @override
  String get masterPassword => 'Master password';

  @override
  String get repeatPassword => 'Repeat the master password';

  @override
  String get noRecovery =>
      'If you forget the master password, the data is lost. There is no recovery.';

  @override
  String get create => 'Create';

  @override
  String get passwordsDiffer => 'The passwords do not match';

  @override
  String get passwordTooWeak =>
      'That password is too weak. Use a longer phrase.';

  @override
  String get weakTitle => 'Weak password';

  @override
  String get weakBody => 'Use this password anyway?';

  @override
  String get useAnyway => 'Use it';

  @override
  String get cancel => 'Cancel';

  @override
  String get unlock => 'Unlock';

  @override
  String get useBiometrics => 'Use fingerprint or face';

  @override
  String get otherVault => 'Use another vault';

  @override
  String get otherVaultTitle => 'Remove this vault from the phone?';

  @override
  String get otherVaultBody => 'The file on Drive is not touched.';

  @override
  String get remove => 'Remove';

  @override
  String get unlockPrompt => 'Unlock rvault';

  @override
  String get enrollPrompt => 'Confirm to turn on biometric unlock';

  @override
  String get offerBiometrics => 'Unlock faster with fingerprint or face?';

  @override
  String get enable => 'Turn on';

  @override
  String get notNow => 'Not now';

  @override
  String get lock => 'Lock';

  @override
  String get errorWrongPassword => 'Wrong password, or the file is damaged';

  @override
  String get errorUnsupportedVersion =>
      'This file was made by a newer version. Update the app.';

  @override
  String get errorNotAVault => 'This file is not an rvault vault';

  @override
  String get errorCloudUnreachable => 'Cannot read the file on Drive';

  @override
  String get errorBiometricsChanged =>
      'Biometrics changed. Enter the master password.';

  @override
  String get errorBiometricsLockout =>
      'Too many attempts. Enter the master password.';

  @override
  String get errorUnknown => 'Something went wrong';

  @override
  String get cloudUnreachable =>
      'Drive is not reachable, using the copy on this phone';

  @override
  String get cloudIncompatible =>
      'The Drive file cannot be merged, using the copy on this phone';

  @override
  String get cloudUploadFailed =>
      'Upload failed, the data is kept on this phone';

  @override
  String get searchHint => 'Search';

  @override
  String get favoritesOnly => 'Favorites only';

  @override
  String get emptyVault => 'This vault has no entries yet';

  @override
  String get noResults => 'No entries found';

  @override
  String get username => 'Username';

  @override
  String get password => 'Password';

  @override
  String get totpCode => 'TOTP code';

  @override
  String get notes => 'Notes';

  @override
  String get websites => 'Websites';

  @override
  String get show => 'Show';

  @override
  String get hide => 'Hide';

  @override
  String get copy => 'Copy';

  @override
  String get openLink => 'Open link';

  @override
  String get entryMissing => 'This entry no longer exists';

  @override
  String get cannotOpenUrl => 'Cannot open the link';

  @override
  String copiedAutoClear(int seconds) {
    return 'Copied, will be cleared in $seconds seconds';
  }
}
