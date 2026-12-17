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
      'Not uploaded yet. The data is kept on this phone and the app will retry.';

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

  @override
  String get addEntry => 'Add entry';

  @override
  String get editEntry => 'Edit entry';

  @override
  String get save => 'Save';

  @override
  String get fieldTitle => 'Title';

  @override
  String get urlsLabel => 'Websites (one per line)';

  @override
  String get tagsLabel => 'Tags (separated by commas)';

  @override
  String get totpLink => 'TOTP link (otpauth://)';

  @override
  String get keepIfEmpty => 'Leave empty to keep it';

  @override
  String get favorite => 'Favorite';

  @override
  String get secureNote => 'Secure note (no password)';

  @override
  String get titleRequired => 'A title is required';

  @override
  String get invalidTotp => 'The TOTP link is not valid';

  @override
  String get saveFailed => 'Could not save. Try again.';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get deleteTitle => 'Delete this entry?';

  @override
  String get deleteBody =>
      'The entry disappears on every device after syncing.';

  @override
  String get generatePassword => 'Generate password';

  @override
  String get generatorTitle => 'Password generator';

  @override
  String get modePassword => 'Random characters';

  @override
  String get modePassphrase => 'Passphrase';

  @override
  String get symbols => 'Symbols';

  @override
  String get regenerate => 'Regenerate';

  @override
  String get useThis => 'Use this password';

  @override
  String get strengthTooWeak => 'Too weak';

  @override
  String get strengthWeak => 'Weak';

  @override
  String get strengthStrong => 'Strong';

  @override
  String lengthLabel(int n) {
    return 'Length: $n';
  }

  @override
  String wordsLabel(int n) {
    return 'Words: $n';
  }

  @override
  String entropyLabel(String bits) {
    return '$bits bits of entropy';
  }

  @override
  String get settings => 'Settings';

  @override
  String get sectionSecurity => 'Security';

  @override
  String get sectionVault => 'Vault';

  @override
  String get lockAfterBackground => 'Lock after leaving the app';

  @override
  String get lockAfterIdle => 'Lock when not touched';

  @override
  String get clipboardClear => 'Clear the clipboard after';

  @override
  String get passwordEvery => 'Ask for the master password again after';

  @override
  String get language => 'Language';

  @override
  String get changePassword => 'Change master password';

  @override
  String get newPassword => 'New master password';

  @override
  String get passwordChanged => 'Master password changed';

  @override
  String get needDrive =>
      'Drive must be reachable to change the master password';

  @override
  String get passwordNotUploaded =>
      'Not uploaded to Drive yet. Stay connected and change the master password again.';

  @override
  String get mergeCopy => 'Merge from another file';

  @override
  String get mergeCopyHint =>
      'Pick a copy of this vault, for example a conflict file';

  @override
  String get nothingNew => 'Nothing new in this file';

  @override
  String get notACopy => 'This file is not a copy of this vault';

  @override
  String get backups => 'Backups on this phone';

  @override
  String get noBackups => 'No backups yet';

  @override
  String get restore => 'Restore';

  @override
  String get restoreTitle => 'Restore this backup?';

  @override
  String get restoreBody =>
      'Newer changes from other devices are merged back in, so restoring cannot erase them.';

  @override
  String get restored => 'Restored';

  @override
  String secondsLabel(int n) {
    return '$n seconds';
  }

  @override
  String minutesLabel(int n) {
    return '$n minutes';
  }

  @override
  String daysLabel(int n) {
    return '$n days';
  }

  @override
  String mergedChanges(int n) {
    return 'Merged $n changes';
  }

  @override
  String get cloudPermissionLost =>
      'Android revoked access to the file on Drive. Pick the vault file again.';

  @override
  String get relinkFile => 'Pick the file again';

  @override
  String mergedFromDrive(int n) {
    return 'Merged $n changes from Drive';
  }

  @override
  String get dismiss => 'Dismiss';

  @override
  String get clearField => 'Remove';

  @override
  String get undoClear => 'Undo';

  @override
  String get clearedOnSave => 'Will be removed when saved';

  @override
  String get customFields => 'Custom fields';

  @override
  String get addField => 'Add field';

  @override
  String get fieldName => 'Field name';

  @override
  String get fieldValue => 'Value';

  @override
  String get hideValue => 'Hide value';

  @override
  String get removeField => 'Remove field';

  @override
  String get invalidFieldName =>
      'Each field needs a name, and names must be unique';

  @override
  String passwordHistory(int n) {
    return 'Password history ($n)';
  }

  @override
  String get currentPassword => 'Current master password';

  @override
  String get currentPasswordWrong => 'The current master password is wrong';
}
