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
  /// **'Chưa tải lên được, dữ liệu vẫn nằm trên máy'**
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
