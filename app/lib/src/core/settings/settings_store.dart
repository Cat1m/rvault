import 'package:shared_preferences/shared_preferences.dart';

import '../native/vault_documents.dart';

abstract interface class SettingsStore {
  Future<VaultDocument?> document();
  Future<void> setDocument(VaultDocument? document);
  Future<String?> deviceId();
  Future<void> setDeviceId(String id);
  Future<DateTime?> lastPassword();
  Future<void> setLastPassword(DateTime? time);
}

class PrefsSettingsStore implements SettingsStore {
  final _prefs = SharedPreferencesAsync();

  static const _uri = 'vault.uri';
  static const _name = 'vault.name';
  static const _device = 'device.id';
  static const _password = 'password.lastUnlockMs';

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
}
