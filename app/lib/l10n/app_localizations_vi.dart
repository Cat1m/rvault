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
}
