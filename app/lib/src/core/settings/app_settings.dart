import 'dart:ui';

import 'package:freezed_annotation/freezed_annotation.dart';

part 'app_settings.freezed.dart';

@freezed
abstract class AppSettings with _$AppSettings {
  const factory AppSettings({
    @Default(Duration(seconds: 30)) Duration backgroundLimit,
    @Default(Duration(minutes: 5)) Duration idleLimit,
    @Default(Duration(seconds: 30)) Duration clipboardClear,
    @Default(Duration(days: 14)) Duration passwordEvery,
    @Default(Locale('vi')) Locale locale,
  }) = _AppSettings;
}
