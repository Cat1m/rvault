import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// No description provided for @homeCoreVersion.
  ///
  /// In vi, this message translates to:
  /// **'Lõi {version}'**
  String homeCoreVersion(String version);

  /// No description provided for @homeCoreUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Không dùng được lõi: {error}'**
  String homeCoreUnavailable(String error);

  /// No description provided for @createVault.
  ///
  /// In vi, this message translates to:
  /// **'Tạo vault mới'**
  String get createVault;

  /// No description provided for @pickVault.
  ///
  /// In vi, this message translates to:
  /// **'Chọn file vault có sẵn'**
  String get pickVault;

  /// No description provided for @masterPassword.
  ///
  /// In vi, this message translates to:
  /// **'Master password'**
  String get masterPassword;

  /// No description provided for @repeatPassword.
  ///
  /// In vi, this message translates to:
  /// **'Nhập lại master password'**
  String get repeatPassword;

  /// No description provided for @noRecovery.
  ///
  /// In vi, this message translates to:
  /// **'Quên master password là mất toàn bộ dữ liệu, không có cách khôi phục.'**
  String get noRecovery;

  /// No description provided for @create.
  ///
  /// In vi, this message translates to:
  /// **'Tạo'**
  String get create;

  /// No description provided for @passwordsDiffer.
  ///
  /// In vi, this message translates to:
  /// **'Hai lần nhập không khớp'**
  String get passwordsDiffer;

  /// No description provided for @passwordTooWeak.
  ///
  /// In vi, this message translates to:
  /// **'Password quá yếu. Hãy dùng một cụm từ dài hơn.'**
  String get passwordTooWeak;

  /// No description provided for @weakTitle.
  ///
  /// In vi, this message translates to:
  /// **'Password hơi yếu'**
  String get weakTitle;

  /// No description provided for @weakBody.
  ///
  /// In vi, this message translates to:
  /// **'Vẫn dùng password này?'**
  String get weakBody;

  /// No description provided for @useAnyway.
  ///
  /// In vi, this message translates to:
  /// **'Vẫn dùng'**
  String get useAnyway;

  /// No description provided for @cancel.
  ///
  /// In vi, this message translates to:
  /// **'Hủy'**
  String get cancel;

  /// No description provided for @unlock.
  ///
  /// In vi, this message translates to:
  /// **'Mở khóa'**
  String get unlock;

  /// No description provided for @useBiometrics.
  ///
  /// In vi, this message translates to:
  /// **'Dùng vân tay / khuôn mặt'**
  String get useBiometrics;

  /// No description provided for @otherVault.
  ///
  /// In vi, this message translates to:
  /// **'Chọn vault khác'**
  String get otherVault;

  /// No description provided for @otherVaultTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ vault này trên điện thoại?'**
  String get otherVaultTitle;

  /// No description provided for @otherVaultBody.
  ///
  /// In vi, this message translates to:
  /// **'File trên Drive vẫn còn nguyên.'**
  String get otherVaultBody;

  /// No description provided for @remove.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ'**
  String get remove;

  /// No description provided for @unlockPrompt.
  ///
  /// In vi, this message translates to:
  /// **'Mở khóa rvault'**
  String get unlockPrompt;

  /// No description provided for @enrollPrompt.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận để bật mở khóa sinh trắc học'**
  String get enrollPrompt;

  /// No description provided for @offerBiometrics.
  ///
  /// In vi, this message translates to:
  /// **'Mở khóa nhanh bằng vân tay hoặc khuôn mặt?'**
  String get offerBiometrics;

  /// No description provided for @enable.
  ///
  /// In vi, this message translates to:
  /// **'Bật'**
  String get enable;

  /// No description provided for @notNow.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get notNow;

  /// No description provided for @lock.
  ///
  /// In vi, this message translates to:
  /// **'Khóa'**
  String get lock;

  /// No description provided for @errorWrongPassword.
  ///
  /// In vi, this message translates to:
  /// **'Sai password, hoặc file bị hỏng'**
  String get errorWrongPassword;

  /// No description provided for @errorUnsupportedVersion.
  ///
  /// In vi, this message translates to:
  /// **'File do phiên bản mới hơn tạo. Hãy cập nhật app.'**
  String get errorUnsupportedVersion;

  /// No description provided for @errorNotAVault.
  ///
  /// In vi, this message translates to:
  /// **'File này không phải vault rvault'**
  String get errorNotAVault;

  /// No description provided for @errorCloudUnreachable.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được file trên Drive'**
  String get errorCloudUnreachable;

  /// No description provided for @errorBiometricsChanged.
  ///
  /// In vi, this message translates to:
  /// **'Vân tay hoặc khuôn mặt đã thay đổi. Hãy nhập master password.'**
  String get errorBiometricsChanged;

  /// No description provided for @errorBiometricsLockout.
  ///
  /// In vi, this message translates to:
  /// **'Thử quá nhiều lần. Hãy nhập master password.'**
  String get errorBiometricsLockout;

  /// No description provided for @errorUnknown.
  ///
  /// In vi, this message translates to:
  /// **'Có lỗi xảy ra'**
  String get errorUnknown;

  /// No description provided for @cloudUnreachable.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được Drive, đang dùng bản trên máy'**
  String get cloudUnreachable;

  /// No description provided for @cloudIncompatible.
  ///
  /// In vi, this message translates to:
  /// **'File trên Drive không merge được, đang dùng bản trên máy'**
  String get cloudIncompatible;

  /// No description provided for @cloudUploadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải lên được. Dữ liệu vẫn nằm trên máy, app sẽ thử lại.'**
  String get cloudUploadFailed;

  /// No description provided for @searchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm kiếm'**
  String get searchHint;

  /// No description provided for @favoritesOnly.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ yêu thích'**
  String get favoritesOnly;

  /// No description provided for @emptyVault.
  ///
  /// In vi, this message translates to:
  /// **'Vault chưa có mục nào'**
  String get emptyVault;

  /// No description provided for @noResults.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy mục nào'**
  String get noResults;

  /// No description provided for @username.
  ///
  /// In vi, this message translates to:
  /// **'Tên đăng nhập'**
  String get username;

  /// No description provided for @password.
  ///
  /// In vi, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @totpCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã TOTP'**
  String get totpCode;

  /// No description provided for @notes.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú'**
  String get notes;

  /// No description provided for @websites.
  ///
  /// In vi, this message translates to:
  /// **'Trang web'**
  String get websites;

  /// No description provided for @show.
  ///
  /// In vi, this message translates to:
  /// **'Hiện'**
  String get show;

  /// No description provided for @hide.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn'**
  String get hide;

  /// No description provided for @copy.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép'**
  String get copy;

  /// No description provided for @openLink.
  ///
  /// In vi, this message translates to:
  /// **'Mở liên kết'**
  String get openLink;

  /// No description provided for @entryMissing.
  ///
  /// In vi, this message translates to:
  /// **'Mục này không còn nữa'**
  String get entryMissing;

  /// No description provided for @cannotOpenUrl.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được liên kết'**
  String get cannotOpenUrl;

  /// No description provided for @copiedAutoClear.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép, sẽ xóa sau {seconds} giây'**
  String copiedAutoClear(int seconds);

  /// No description provided for @addEntry.
  ///
  /// In vi, this message translates to:
  /// **'Thêm mục'**
  String get addEntry;

  /// No description provided for @editEntry.
  ///
  /// In vi, this message translates to:
  /// **'Sửa mục'**
  String get editEntry;

  /// No description provided for @save.
  ///
  /// In vi, this message translates to:
  /// **'Lưu'**
  String get save;

  /// No description provided for @fieldTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tiêu đề'**
  String get fieldTitle;

  /// No description provided for @urlsLabel.
  ///
  /// In vi, this message translates to:
  /// **'Địa chỉ web (mỗi dòng một địa chỉ)'**
  String get urlsLabel;

  /// No description provided for @tagsLabel.
  ///
  /// In vi, this message translates to:
  /// **'Thẻ (cách nhau bằng dấu phẩy)'**
  String get tagsLabel;

  /// No description provided for @totpLink.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết TOTP (otpauth://)'**
  String get totpLink;

  /// No description provided for @keepIfEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Để trống để giữ nguyên'**
  String get keepIfEmpty;

  /// No description provided for @favorite.
  ///
  /// In vi, this message translates to:
  /// **'Yêu thích'**
  String get favorite;

  /// No description provided for @secureNote.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú bảo mật (không có password)'**
  String get secureNote;

  /// No description provided for @titleRequired.
  ///
  /// In vi, this message translates to:
  /// **'Cần có tiêu đề'**
  String get titleRequired;

  /// No description provided for @invalidTotp.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết TOTP không hợp lệ'**
  String get invalidTotp;

  /// No description provided for @saveFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được. Hãy thử lại.'**
  String get saveFailed;

  /// No description provided for @edit.
  ///
  /// In vi, this message translates to:
  /// **'Sửa'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In vi, this message translates to:
  /// **'Xóa'**
  String get delete;

  /// No description provided for @deleteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xóa mục này?'**
  String get deleteTitle;

  /// No description provided for @deleteBody.
  ///
  /// In vi, this message translates to:
  /// **'Mục sẽ biến mất trên mọi thiết bị sau khi đồng bộ.'**
  String get deleteBody;

  /// No description provided for @generatePassword.
  ///
  /// In vi, this message translates to:
  /// **'Tạo password'**
  String get generatePassword;

  /// No description provided for @generatorTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bộ tạo password'**
  String get generatorTitle;

  /// No description provided for @modePassword.
  ///
  /// In vi, this message translates to:
  /// **'Ký tự ngẫu nhiên'**
  String get modePassword;

  /// No description provided for @modePassphrase.
  ///
  /// In vi, this message translates to:
  /// **'Cụm từ'**
  String get modePassphrase;

  /// No description provided for @symbols.
  ///
  /// In vi, this message translates to:
  /// **'Ký tự đặc biệt'**
  String get symbols;

  /// No description provided for @regenerate.
  ///
  /// In vi, this message translates to:
  /// **'Tạo lại'**
  String get regenerate;

  /// No description provided for @useThis.
  ///
  /// In vi, this message translates to:
  /// **'Dùng password này'**
  String get useThis;

  /// No description provided for @strengthTooWeak.
  ///
  /// In vi, this message translates to:
  /// **'Quá yếu'**
  String get strengthTooWeak;

  /// No description provided for @strengthWeak.
  ///
  /// In vi, this message translates to:
  /// **'Yếu'**
  String get strengthWeak;

  /// No description provided for @strengthStrong.
  ///
  /// In vi, this message translates to:
  /// **'Mạnh'**
  String get strengthStrong;

  /// No description provided for @lengthLabel.
  ///
  /// In vi, this message translates to:
  /// **'Độ dài: {n}'**
  String lengthLabel(int n);

  /// No description provided for @wordsLabel.
  ///
  /// In vi, this message translates to:
  /// **'Số từ: {n}'**
  String wordsLabel(int n);

  /// No description provided for @entropyLabel.
  ///
  /// In vi, this message translates to:
  /// **'{bits} bit entropy'**
  String entropyLabel(String bits);

  /// No description provided for @settings.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt'**
  String get settings;

  /// No description provided for @sectionSecurity.
  ///
  /// In vi, this message translates to:
  /// **'Bảo mật'**
  String get sectionSecurity;

  /// No description provided for @sectionVault.
  ///
  /// In vi, this message translates to:
  /// **'Vault'**
  String get sectionVault;

  /// No description provided for @lockAfterBackground.
  ///
  /// In vi, this message translates to:
  /// **'Khóa khi rời app'**
  String get lockAfterBackground;

  /// No description provided for @lockAfterIdle.
  ///
  /// In vi, this message translates to:
  /// **'Khóa khi không chạm vào'**
  String get lockAfterIdle;

  /// No description provided for @clipboardClear.
  ///
  /// In vi, this message translates to:
  /// **'Xóa clipboard sau'**
  String get clipboardClear;

  /// No description provided for @passwordEvery.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi lại master password sau'**
  String get passwordEvery;

  /// No description provided for @language.
  ///
  /// In vi, this message translates to:
  /// **'Ngôn ngữ'**
  String get language;

  /// No description provided for @changePassword.
  ///
  /// In vi, this message translates to:
  /// **'Đổi master password'**
  String get changePassword;

  /// No description provided for @newPassword.
  ///
  /// In vi, this message translates to:
  /// **'Master password mới'**
  String get newPassword;

  /// No description provided for @passwordChanged.
  ///
  /// In vi, this message translates to:
  /// **'Đã đổi master password'**
  String get passwordChanged;

  /// No description provided for @needDrive.
  ///
  /// In vi, this message translates to:
  /// **'Cần kết nối Drive để đổi master password'**
  String get needDrive;

  /// No description provided for @passwordNotUploaded.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải lên Drive được. Hãy giữ kết nối rồi đổi lại master password.'**
  String get passwordNotUploaded;

  /// No description provided for @mergeCopy.
  ///
  /// In vi, this message translates to:
  /// **'Gộp từ file khác'**
  String get mergeCopy;

  /// No description provided for @mergeCopyHint.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một bản sao của vault này, ví dụ file conflict'**
  String get mergeCopyHint;

  /// No description provided for @nothingNew.
  ///
  /// In vi, this message translates to:
  /// **'Không có gì mới trong file này'**
  String get nothingNew;

  /// No description provided for @notACopy.
  ///
  /// In vi, this message translates to:
  /// **'File này không phải bản sao của vault này'**
  String get notACopy;

  /// No description provided for @backups.
  ///
  /// In vi, this message translates to:
  /// **'Bản sao lưu trên máy'**
  String get backups;

  /// No description provided for @noBackups.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có bản sao lưu nào'**
  String get noBackups;

  /// No description provided for @restore.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục'**
  String get restore;

  /// No description provided for @restoreTitle.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục bản sao lưu này?'**
  String get restoreTitle;

  /// No description provided for @restoreBody.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi mới hơn từ thiết bị khác sẽ được gộp lại, nên khôi phục không xóa được chúng.'**
  String get restoreBody;

  /// No description provided for @restored.
  ///
  /// In vi, this message translates to:
  /// **'Đã khôi phục'**
  String get restored;

  /// No description provided for @secondsLabel.
  ///
  /// In vi, this message translates to:
  /// **'{n} giây'**
  String secondsLabel(int n);

  /// No description provided for @minutesLabel.
  ///
  /// In vi, this message translates to:
  /// **'{n} phút'**
  String minutesLabel(int n);

  /// No description provided for @daysLabel.
  ///
  /// In vi, this message translates to:
  /// **'{n} ngày'**
  String daysLabel(int n);

  /// No description provided for @mergedChanges.
  ///
  /// In vi, this message translates to:
  /// **'Đã gộp {n} thay đổi'**
  String mergedChanges(int n);

  /// No description provided for @cloudPermissionLost.
  ///
  /// In vi, this message translates to:
  /// **'Android đã thu hồi quyền đọc file trên Drive. Hãy chọn lại đúng file vault.'**
  String get cloudPermissionLost;

  /// No description provided for @relinkFile.
  ///
  /// In vi, this message translates to:
  /// **'Chọn lại file'**
  String get relinkFile;

  /// No description provided for @mergedFromDrive.
  ///
  /// In vi, this message translates to:
  /// **'Đã gộp {n} thay đổi từ Drive'**
  String mergedFromDrive(int n);

  /// No description provided for @dismiss.
  ///
  /// In vi, this message translates to:
  /// **'Đóng'**
  String get dismiss;

  /// No description provided for @clearField.
  ///
  /// In vi, this message translates to:
  /// **'Xóa'**
  String get clearField;

  /// No description provided for @undoClear.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get undoClear;

  /// No description provided for @clearedOnSave.
  ///
  /// In vi, this message translates to:
  /// **'Sẽ xóa khi lưu'**
  String get clearedOnSave;

  /// No description provided for @customFields.
  ///
  /// In vi, this message translates to:
  /// **'Trường tùy chỉnh'**
  String get customFields;

  /// No description provided for @addField.
  ///
  /// In vi, this message translates to:
  /// **'Thêm trường'**
  String get addField;

  /// No description provided for @fieldName.
  ///
  /// In vi, this message translates to:
  /// **'Tên trường'**
  String get fieldName;

  /// No description provided for @fieldValue.
  ///
  /// In vi, this message translates to:
  /// **'Giá trị'**
  String get fieldValue;

  /// No description provided for @hideValue.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn giá trị'**
  String get hideValue;

  /// No description provided for @removeField.
  ///
  /// In vi, this message translates to:
  /// **'Xóa trường'**
  String get removeField;

  /// No description provided for @invalidFieldName.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi trường cần một tên và không được trùng tên'**
  String get invalidFieldName;

  /// No description provided for @passwordHistory.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử password ({n})'**
  String passwordHistory(int n);

  /// No description provided for @currentPassword.
  ///
  /// In vi, this message translates to:
  /// **'Master password hiện tại'**
  String get currentPassword;

  /// No description provided for @currentPasswordWrong.
  ///
  /// In vi, this message translates to:
  /// **'Master password hiện tại không đúng'**
  String get currentPasswordWrong;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
