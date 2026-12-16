import 'dart:typed_data';

import '../../rust/api/tools.dart' as tools;
import '../../rust/api/types.dart';
import '../../rust/api/vault.dart' as vault;

abstract interface class VaultGateway {
  Future<vault.VaultSession> create(LocalPaths paths, String password);
  Future<vault.VaultSession> openWithPassword(
    LocalPaths paths,
    String password,
  );
  Future<vault.VaultSession> openWithKey(LocalPaths paths, Uint8List key);
  Future<String> newDeviceId();
  Future<Strength> assessStrength(String password);
  Future<Generated> generatePassword(int length, bool symbols);
  Future<Generated> generatePassphrase(int words);
}

class BridgeVaultGateway implements VaultGateway {
  @override
  Future<vault.VaultSession> create(LocalPaths paths, String password) =>
      vault.createVault(paths: paths, password: password);

  @override
  Future<vault.VaultSession> openWithPassword(
    LocalPaths paths,
    String password,
  ) => vault.openWithPassword(paths: paths, password: password);

  @override
  Future<vault.VaultSession> openWithKey(LocalPaths paths, Uint8List key) =>
      vault.openWithKey(paths: paths, key: key);

  @override
  Future<String> newDeviceId() => tools.newDeviceId();

  @override
  Future<Strength> assessStrength(String password) =>
      tools.assessStrength(password: password);

  @override
  Future<Generated> generatePassword(int length, bool symbols) =>
      tools.generatePassword(length: length, symbols: symbols);

  @override
  Future<Generated> generatePassphrase(int words) =>
      tools.generatePassphrase(words: words);
}
