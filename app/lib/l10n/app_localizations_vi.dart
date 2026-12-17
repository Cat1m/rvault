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
  String get cloudUploadFailed =>
      'Chưa tải lên được. Dữ liệu vẫn nằm trên máy, app sẽ thử lại.';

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

  @override
  String get addEntry => 'Thêm mục';

  @override
  String get editEntry => 'Sửa mục';

  @override
  String get save => 'Lưu';

  @override
  String get fieldTitle => 'Tiêu đề';

  @override
  String get urlsLabel => 'Địa chỉ web (mỗi dòng một địa chỉ)';

  @override
  String get tagsLabel => 'Thẻ (cách nhau bằng dấu phẩy)';

  @override
  String get totpLink => 'Liên kết TOTP (otpauth://)';

  @override
  String get keepIfEmpty => 'Để trống để giữ nguyên';

  @override
  String get favorite => 'Yêu thích';

  @override
  String get secureNote => 'Ghi chú bảo mật (không có password)';

  @override
  String get titleRequired => 'Cần có tiêu đề';

  @override
  String get invalidTotp => 'Liên kết TOTP không hợp lệ';

  @override
  String get saveFailed => 'Không lưu được. Hãy thử lại.';

  @override
  String get edit => 'Sửa';

  @override
  String get delete => 'Xóa';

  @override
  String get deleteTitle => 'Xóa mục này?';

  @override
  String get deleteBody => 'Mục sẽ biến mất trên mọi thiết bị sau khi đồng bộ.';

  @override
  String get generatePassword => 'Tạo password';

  @override
  String get generatorTitle => 'Bộ tạo password';

  @override
  String get modePassword => 'Ký tự ngẫu nhiên';

  @override
  String get modePassphrase => 'Cụm từ';

  @override
  String get symbols => 'Ký tự đặc biệt';

  @override
  String get regenerate => 'Tạo lại';

  @override
  String get useThis => 'Dùng password này';

  @override
  String get strengthTooWeak => 'Quá yếu';

  @override
  String get strengthWeak => 'Yếu';

  @override
  String get strengthStrong => 'Mạnh';

  @override
  String lengthLabel(int n) {
    return 'Độ dài: $n';
  }

  @override
  String wordsLabel(int n) {
    return 'Số từ: $n';
  }

  @override
  String entropyLabel(String bits) {
    return '$bits bit entropy';
  }

  @override
  String get settings => 'Cài đặt';

  @override
  String get sectionSecurity => 'Bảo mật';

  @override
  String get sectionVault => 'Vault';

  @override
  String get lockAfterBackground => 'Khóa khi rời app';

  @override
  String get lockAfterIdle => 'Khóa khi không chạm vào';

  @override
  String get clipboardClear => 'Xóa clipboard sau';

  @override
  String get passwordEvery => 'Hỏi lại master password sau';

  @override
  String get language => 'Ngôn ngữ';

  @override
  String get changePassword => 'Đổi master password';

  @override
  String get newPassword => 'Master password mới';

  @override
  String get passwordChanged => 'Đã đổi master password';

  @override
  String get needDrive => 'Cần kết nối Drive để đổi master password';

  @override
  String get passwordNotUploaded =>
      'Chưa tải lên Drive được. Hãy giữ kết nối rồi đổi lại master password.';

  @override
  String get mergeCopy => 'Gộp từ file khác';

  @override
  String get mergeCopyHint =>
      'Chọn một bản sao của vault này, ví dụ file conflict';

  @override
  String get nothingNew => 'Không có gì mới trong file này';

  @override
  String get notACopy => 'File này không phải bản sao của vault này';

  @override
  String get backups => 'Bản sao lưu trên máy';

  @override
  String get noBackups => 'Chưa có bản sao lưu nào';

  @override
  String get restore => 'Khôi phục';

  @override
  String get restoreTitle => 'Khôi phục bản sao lưu này?';

  @override
  String get restoreBody =>
      'Thay đổi mới hơn từ thiết bị khác sẽ được gộp lại, nên khôi phục không xóa được chúng.';

  @override
  String get restored => 'Đã khôi phục';

  @override
  String secondsLabel(int n) {
    return '$n giây';
  }

  @override
  String minutesLabel(int n) {
    return '$n phút';
  }

  @override
  String daysLabel(int n) {
    return '$n ngày';
  }

  @override
  String mergedChanges(int n) {
    return 'Đã gộp $n thay đổi';
  }

  @override
  String get cloudPermissionLost =>
      'Android đã thu hồi quyền đọc file trên Drive. Hãy chọn lại đúng file vault.';

  @override
  String get relinkFile => 'Chọn lại file';

  @override
  String mergedFromDrive(int n) {
    return 'Đã gộp $n thay đổi từ Drive';
  }

  @override
  String get dismiss => 'Đóng';

  @override
  String get clearField => 'Xóa';

  @override
  String get undoClear => 'Hoàn tác';

  @override
  String get clearedOnSave => 'Sẽ xóa khi lưu';

  @override
  String get customFields => 'Trường tùy chỉnh';

  @override
  String get addField => 'Thêm trường';

  @override
  String get fieldName => 'Tên trường';

  @override
  String get fieldValue => 'Giá trị';

  @override
  String get hideValue => 'Ẩn giá trị';

  @override
  String get removeField => 'Xóa trường';

  @override
  String get invalidFieldName =>
      'Mỗi trường cần một tên và không được trùng tên';

  @override
  String passwordHistory(int n) {
    return 'Lịch sử password ($n)';
  }

  @override
  String get currentPassword => 'Master password hiện tại';

  @override
  String get currentPasswordWrong => 'Master password hiện tại không đúng';
}
