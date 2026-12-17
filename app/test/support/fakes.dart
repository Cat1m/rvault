import 'dart:io';
import 'dart:typed_data';

import 'package:app/src/core/bridge/core_info.dart';
import 'package:app/src/core/bridge/vault_gateway.dart';
import 'package:app/src/core/native/biometric_store.dart';
import 'package:app/src/core/native/device.dart';
import 'package:app/src/core/native/native_channel.dart';
import 'package:app/src/core/native/url_opener.dart';
import 'package:app/src/core/native/vault_documents.dart';
import 'package:app/src/core/settings/app_settings.dart';
import 'package:app/src/core/settings/settings_store.dart';
import 'package:app/src/rust/api/types.dart';
import 'package:app/src/rust/api/vault.dart';
import 'package:mocktail/mocktail.dart';

const wrongPassword = BridgeError(
  kind: ErrorKind.wrongPasswordOrCorrupted,
  message: 'wrong',
);

class FakeSession extends Mock implements VaultSession {}

EntryItem entryItem(
  String id,
  String title, {
  String? username,
  List<String> tags = const [],
  List<String> urls = const [],
  bool favorite = false,
}) => EntryItem(
  id: id,
  title: title,
  username: username,
  urls: urls,
  tags: tags,
  favorite: favorite,
  isSecureNote: false,
);

void stubEntry(
  VaultSession s,
  EntryItem item, {
  String? password,
  String? notes,
  TotpNow Function()? totp,
  List<CustomFieldInput> customFields = const [],
  List<HistoryItem> history = const [],
}) {
  when(() => s.detail(id: item.id)).thenAnswer(
    (_) async => EntryDetail(
      item: item,
      hasPassword: password != null,
      hasNotes: notes != null,
      hasTotp: totp != null,
      customFields: [
        for (final f in customFields)
          CustomFieldInfo(name: f.name, hidden: f.hidden),
      ],
      historyCount: history.length,
      modifiedAt: 0,
    ),
  );
  if (password != null) {
    when(() => s.revealPassword(id: item.id)).thenAnswer((_) async => password);
  }
  if (notes != null) {
    when(() => s.revealNotes(id: item.id)).thenAnswer((_) async => notes);
  }
  if (totp != null) {
    when(() => s.totpNow(id: item.id)).thenAnswer((_) async => totp());
  }
  when(() => s.revealCustomFields(id: item.id))
      .thenAnswer((_) async => customFields);
  when(() => s.passwordHistory(id: item.id)).thenAnswer((_) async => history);
}

FakeSession fakeSession({
  int pulled = 0,
  int healed = 0,
  List<EntryItem> items = const [],
}) {
  final s = FakeSession();
  when(
    () => s.list(
      query: any(named: 'query'),
      tag: any(named: 'tag'),
      favoritesOnly: any(named: 'favoritesOnly'),
    ),
  ).thenAnswer((call) async {
    final query = (call.namedArguments[#query] as String?)?.toLowerCase();
    final tag = call.namedArguments[#tag] as String?;
    final favoritesOnly = call.namedArguments[#favoritesOnly] as bool;
    return [
      for (final e in items)
        if ((query == null ||
                e.title.toLowerCase().contains(query) ||
                (e.username ?? '').toLowerCase().contains(query)) &&
            (tag == null || e.tags.contains(tag)) &&
            (!favoritesOnly || e.favorite))
          e,
    ];
  });
  when(() => s.pull(remote: any(named: 'remote')))
      .thenAnswer((_) async => pulled);
  when(s.healedFromMirror).thenAnswer((_) async => healed);
  when(s.save).thenAnswer(
    (_) async => const SaveResult(mergedFromDisk: false, entriesChanged: 0),
  );
  when(s.fileBytes).thenAnswer((_) async => Uint8List.fromList([7, 7]));
  when(() => s.verifyUpload(uploaded: any(named: 'uploaded')))
      .thenAnswer((_) async {});
  when(() => s.changePassword(newPassword: any(named: 'newPassword')))
      .thenAnswer(
        (_) async => const SaveResult(mergedFromDisk: false, entriesChanged: 0),
      );
  when(() => s.checkPassword(password: any(named: 'password')))
      .thenAnswer((_) async => true);
  when(() => s.mergeCopy(copy: any(named: 'copy'))).thenAnswer((_) async => 0);
  when(() => s.restoreBackup(path: any(named: 'path')))
      .thenAnswer((_) async {});
  when(s.listBackups).thenAnswer((_) async => []);
  when(s.vaultKey).thenAnswer((_) async => Uint8List.fromList([1, 2, 3]));
  return s;
}

class FakeDocuments implements VaultDocuments {
  VaultDocument? chosen = const VaultDocument(uri: 'content://v', name: 'v');
  Uint8List? remote;
  bool offline = false;
  bool failWrites = false;
  NativeErrorKind? readFailure;
  int writes = 0;

  @override
  Future<VaultDocument?> pick() async => chosen;

  @override
  Future<VaultDocument?> create(String suggestedName) async => chosen;

  @override
  Future<Uint8List> read(String uri) async {
    if (offline) throw NativeError(readFailure ?? NativeErrorKind.io);
    return remote!;
  }

  @override
  Future<void> write(String uri, Uint8List bytes) async {
    writes++;
    if (offline || failWrites) throw const NativeError(NativeErrorKind.io);
    remote = bytes;
  }
}

class FakeSettings implements SettingsStore {
  VaultDocument? doc;
  String? device;
  DateTime? password;
  AppSettings stored = const AppSettings();
  bool hasPending = false;
  bool hasPendingHeader = false;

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
  @override
  Future<bool> pendingUpload() async => hasPending;
  @override
  Future<void> setPendingUpload(bool value) async => hasPending = value;
  @override
  Future<bool> pendingHeader() async => hasPendingHeader;
  @override
  Future<void> setPendingHeader(bool value) async => hasPendingHeader = value;
  @override
  Future<AppSettings> settings() async => stored;
  @override
  Future<void> saveSettings(AppSettings settings) async => stored = settings;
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
  int? lastLength;
  bool? lastSymbols;
  int? lastWords;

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
  Future<Generated> generatePassword(int length, bool symbols) async {
    lastLength = length;
    lastSymbols = symbols;
    return Generated(value: 'x' * length, entropyBits: length * 5);
  }

  @override
  Future<Generated> generatePassphrase(int words) async {
    lastWords = words;
    return Generated(
      value: List.filled(words, 'word').join('-'),
      entropyBits: words * 12.9,
    );
  }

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

class FakeCoreInfo implements CoreInfo {
  @override
  Future<String> version() async => '9.9.9';
}

class FakeClipboard implements SecureClipboard {
  final copies = <String>[];
  Duration? clearAfter;

  @override
  Future<void> copy(String text, {required Duration clearAfter}) async {
    copies.add(text);
    this.clearAfter = clearAfter;
  }
}

class FakeUrlOpener implements UrlOpener {
  final opened = <Uri>[];

  @override
  Future<bool> open(Uri url) async {
    opened.add(url);
    return true;
  }
}
