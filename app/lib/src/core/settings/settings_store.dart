import 'dart:ui';

import 'package:shared_preferences/shared_preferences.dart';

import '../native/vault_documents.dart';
import 'app_settings.dart';

abstract interface class SettingsStore {
  Future<VaultDocument?> document();
  Future<void> setDocument(VaultDocument? document);
  Future<String?> deviceId();
  Future<void> setDeviceId(String id);
  Future<DateTime?> lastPassword();
  Future<void> setLastPassword(DateTime? time);
  Future<bool> pendingUpload();
  Future<void> setPendingUpload(bool pending);
  Future<bool> pendingHeader();
  Future<void> setPendingHeader(bool pending);
  Future<AppSettings> settings();
  Future<void> saveSettings(AppSettings settings);
}

class PrefsSettingsStore implements SettingsStore {
  final _prefs = SharedPreferencesAsync();

  static const _uri = 'vault.uri';
  static const _name = 'vault.name';
  static const _device = 'device.id';
  static const _password = 'password.lastUnlockMs';
  static const _pendingUpload = 'sync.pendingUpload';
  static const _pendingHeader = 'sync.pendingHeader';
  static const _background = 'settings.backgroundSeconds';
  static const _idle = 'settings.idleSeconds';
  static const _clipboard = 'settings.clipboardSeconds';
  static const _passwordDays = 'settings.passwordDays';
  static const _locale = 'settings.locale';

  @override
  Future<VaultDocument?> document() async {
    final uri = await _prefs.getString(_uri);
    if (uri == null) return null;
    return VaultDocument(uri: uri, name: await _prefs.getString(_name) ?? '');
  }

  @override
  Future<void> setDocument(VaultDocument? document) async {
    if (document == null) {
      await _prefs.remove(_uri);
      await _prefs.remove(_name);
    } else {
      await _prefs.setString(_uri, document.uri);
      await _prefs.setString(_name, document.name);
    }
  }

  @override
  Future<String?> deviceId() => _prefs.getString(_device);

  @override
  Future<void> setDeviceId(String id) => _prefs.setString(_device, id);

  @override
  Future<DateTime?> lastPassword() async {
    final ms = await _prefs.getInt(_password);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  @override
  Future<void> setLastPassword(DateTime? time) => time == null
      ? _prefs.remove(_password)
      : _prefs.setInt(_password, time.millisecondsSinceEpoch);

  @override
  Future<bool> pendingUpload() async =>
      await _prefs.getBool(_pendingUpload) ?? false;

  @override
  Future<void> setPendingUpload(bool pending) =>
      _prefs.setBool(_pendingUpload, pending);

  @override
  Future<bool> pendingHeader() async =>
      await _prefs.getBool(_pendingHeader) ?? false;

  @override
  Future<void> setPendingHeader(bool pending) =>
      _prefs.setBool(_pendingHeader, pending);

  @override
  Future<AppSettings> settings() async {
    const defaults = AppSettings();
    Future<Duration> read(String key, Duration fallback, Duration unit) async {
      final n = await _prefs.getInt(key);
      return n == null ? fallback : unit * n;
    }

    return AppSettings(
      backgroundLimit: await read(
        _background,
        defaults.backgroundLimit,
        const Duration(seconds: 1),
      ),
      idleLimit: await read(
        _idle,
        defaults.idleLimit,
        const Duration(seconds: 1),
      ),
      clipboardClear: await read(
        _clipboard,
        defaults.clipboardClear,
        const Duration(seconds: 1),
      ),
      passwordEvery: await read(
        _passwordDays,
        defaults.passwordEvery,
        const Duration(days: 1),
      ),
      locale: Locale(await _prefs.getString(_locale) ?? 'vi'),
    );
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    await _prefs.setInt(_background, settings.backgroundLimit.inSeconds);
    await _prefs.setInt(_idle, settings.idleLimit.inSeconds);
    await _prefs.setInt(_clipboard, settings.clipboardClear.inSeconds);
    await _prefs.setInt(_passwordDays, settings.passwordEvery.inDays);
    await _prefs.setString(_locale, settings.locale.languageCode);
  }
}
