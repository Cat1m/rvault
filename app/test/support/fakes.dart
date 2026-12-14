import 'dart:io';
import 'dart:typed_data';

import 'package:app/src/core/bridge/vault_gateway.dart';
import 'package:app/src/core/native/biometric_store.dart';
import 'package:app/src/core/native/device.dart';
import 'package:app/src/core/native/native_channel.dart';
import 'package:app/src/core/native/vault_documents.dart';
import 'package:app/src/core/settings/settings_store.dart';
import 'package:app/src/rust/api/types.dart';
import 'package:app/src/rust/api/vault.dart';
import 'package:mocktail/mocktail.dart';

const wrongPassword = BridgeError(
  kind: ErrorKind.wrongPasswordOrCorrupted,
  message: 'wrong',
);

class FakeSession extends Mock implements VaultSession {}

FakeSession fakeSession({int pulled = 0, int healed = 0}) {
  final s = FakeSession();
  when(() => s.pull(remote: any(named: 'remote')))
      .thenAnswer((_) async => pulled);
  when(s.healedFromMirror).thenAnswer((_) async => healed);
  when(s.save).thenAnswer(
    (_) async => const SaveResult(mergedFromDisk: false, entriesChanged: 0),
  );
  when(s.fileBytes).thenAnswer((_) async => Uint8List.fromList([7, 7]));
  when(() => s.verifyUpload(uploaded: any(named: 'uploaded')))
      .thenAnswer((_) async {});
  when(s.vaultKey).thenAnswer((_) async => Uint8List.fromList([1, 2, 3]));
  return s;
}

class FakeDocuments implements VaultDocuments {
  VaultDocument? chosen = const VaultDocument(uri: 'content://v', name: 'v');
  Uint8List? remote;
  bool offline = false;

  @override
  Future<VaultDocument?> pick() async => chosen;

  @override
  Future<VaultDocument?> create(String suggestedName) async => chosen;

  @override
  Future<Uint8List> read(String uri) async {
    if (offline) throw const NativeError(NativeErrorKind.io);
    return remote!;
  }

  @override
  Future<void> write(String uri, Uint8List bytes) async {
    if (offline) throw const NativeError(NativeErrorKind.io);
    remote = bytes;
  }
}

class FakeSettings implements SettingsStore {
  VaultDocument? doc;
  String? device;
  DateTime? password;

  @override
  Future<VaultDocument?> document() async => doc;
  @override
  Future<void> setDocument(VaultDocument? document) async => doc = document;
  @override
  Future<String?> deviceId() async => device;
  @override
  Future<void> setDeviceId(String id) async => device = id;
  @override
  Future<DateTime?> lastPassword() async => password;
  @override
  Future<void> setLastPassword(DateTime? time) async => password = time;
}

class FakeDirs implements AppDirs {
  FakeDirs(this.dir);

  final Directory dir;

  @override
  Future<String> dataDir() async => dir.path;
}

/// Opens a local file only when its first byte matches the password.
class FakeGateway implements VaultGateway {
  final Map<String, int> passwords = {'old': 1, 'new': 2};
  FakeSession session = fakeSession();

  @override
  Future<VaultSession> create(LocalPaths paths, String password) async {
    await File(paths.vaultPath).writeAsBytes([passwords[password] ?? 0]);
    return session;
  }

  @override
  Future<VaultSession> openWithPassword(
    LocalPaths paths,
    String password,
  ) async {
    final bytes = await File(paths.vaultPath).readAsBytes();
    if (bytes.first != passwords[password]) throw wrongPassword;
    return session;
  }

  @override
  Future<VaultSession> openWithKey(LocalPaths paths, Uint8List key) async =>
      session;

  @override
  Future<String> newDeviceId() async => 'device-1';

  @override
  Future<Strength> assessStrength(String password) async => Strength(
    score: password.length > 8 ? 4 : 1,
    verdict: password.length > 8
        ? StrengthVerdict.strong
        : StrengthVerdict.tooWeak,
    hints: const [],
  );
}

class FakeBiometrics implements BiometricStore {
  BiometricStatus available = BiometricStatus.available;
  Uint8List? stored;
  NativeErrorKind? failure;

  void _check() {
    if (failure case final kind?) throw NativeError(kind);
  }

  @override
  Future<BiometricStatus> status() async => available;
  @override
  Future<bool> hasKey() async => stored != null;
  @override
  Future<void> save(
    Uint8List secret, {
    required String title,
    required String cancel,
  }) async {
    _check();
    stored = Uint8List.fromList(secret);
  }

  @override
  Future<Uint8List> load({
    required String title,
    required String cancel,
  }) async {
    _check();
    return Uint8List.fromList(stored!);
  }

  @override
  Future<void> clear() async => stored = null;
}
