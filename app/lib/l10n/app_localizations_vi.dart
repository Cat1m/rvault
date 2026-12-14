// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String homeCoreVersion(String version) {
    return 'Lõi $version';
  }

  @override
  String homeCoreUnavailable(String error) {
    return 'Không dùng được lõi: $error';
  }

  @override
  String get createVault => 'Tạo vault mới';

  @override
  String get pickVault => 'Chọn file vault có sẵn';

  @override
  String get masterPassword => 'Master password';

  @override
  String get repeatPassword => 'Nhập lại master password';

  @override
  String get noRecovery =>
      'Quên master password là mất toàn bộ dữ liệu, không có cách khôi phục.';

  @override
  String get create => 'Tạo';

  @override
  String get passwordsDiffer => 'Hai lần nhập không khớp';

  @override
  String get passwordTooWeak =>
      'Password quá yếu. Hãy dùng một cụm từ dài hơn.';

  @override
  String get weakTitle => 'Password hơi yếu';

  @override
  String get weakBody => 'Vẫn dùng password này?';

  @override
  String get useAnyway => 'Vẫn dùng';

  @override
  String get cancel => 'Hủy';

  @override
  String get unlock => 'Mở khóa';

  @override
  String get useBiometrics => 'Dùng vân tay / khuôn mặt';

  @override
  String get otherVault => 'Chọn vault khác';

  @override
  String get otherVaultTitle => 'Bỏ vault này trên điện thoại?';

  @override
  String get otherVaultBody => 'File trên Drive vẫn còn nguyên.';

  @override
  String get remove => 'Bỏ';

  @override
  String get unlockPrompt => 'Mở khóa rvault';

  @override
  String get enrollPrompt => 'Xác nhận để bật mở khóa sinh trắc học';

  @override
  String get offerBiometrics => 'Mở khóa nhanh bằng vân tay hoặc khuôn mặt?';

  @override
  String get enable => 'Bật';

  @override
  String get notNow => 'Để sau';

  @override
  String get lock => 'Khóa';

  @override
  String get errorWrongPassword => 'Sai password, hoặc file bị hỏng';

  @override
  String get errorUnsupportedVersion =>
      'File do phiên bản mới hơn tạo. Hãy cập nhật app.';

  @override
  String get errorNotAVault => 'File này không phải vault rvault';

  @override
  String get errorCloudUnreachable => 'Không đọc được file trên Drive';

  @override
  String get errorBiometricsChanged =>
      'Vân tay hoặc khuôn mặt đã thay đổi. Hãy nhập master password.';

  @override
  String get errorBiometricsLockout =>
      'Thử quá nhiều lần. Hãy nhập master password.';

  @override
  String get errorUnknown => 'Có lỗi xảy ra';

  @override
  String get cloudUnreachable => 'Chưa đọc được Drive, đang dùng bản trên máy';

  @override
  String get cloudIncompatible =>
      'File trên Drive không merge được, đang dùng bản trên máy';

  @override
  String get cloudUploadFailed => 'Chưa tải lên được, dữ liệu vẫn nằm trên máy';

  @override
  String get searchHint => 'Tìm kiếm';

  @override
  String get favoritesOnly => 'Chỉ yêu thích';

  @override
  String get emptyVault => 'Vault chưa có mục nào';

  @override
  String get noResults => 'Không tìm thấy mục nào';

  @override
  String get username => 'Tên đăng nhập';

  @override
  String get password => 'Password';

  @override
  String get totpCode => 'Mã TOTP';

  @override
  String get notes => 'Ghi chú';

  @override
  String get websites => 'Trang web';

  @override
  String get show => 'Hiện';

  @override
  String get hide => 'Ẩn';

  @override
  String get copy => 'Sao chép';

  @override
  String get openLink => 'Mở liên kết';

  @override
  String get entryMissing => 'Mục này không còn nữa';

  @override
  String get cannotOpenUrl => 'Không mở được liên kết';

  @override
  String copiedAutoClear(int seconds) {
    return 'Đã sao chép, sẽ xóa sau $seconds giây';
  }
}
