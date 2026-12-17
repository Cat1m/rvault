import 'dart:io';
import 'dart:typed_data';

import 'package:app/src/app/rvault_app.dart';
import 'package:app/src/core/bridge/vault_gateway.dart';
import 'package:app/src/core/di/di.dart';
import 'package:app/src/core/native/biometric_store.dart';
import 'package:app/src/core/native/device.dart';
import 'package:app/src/core/native/url_opener.dart';
import 'package:app/src/core/native/vault_documents.dart';
import 'package:app/src/core/settings/settings_cubit.dart';
import 'package:app/src/core/settings/settings_store.dart';
import 'package:app/src/features/session/session_cubit.dart';
import 'package:app/src/rust/api/types.dart';
import 'package:app/src/rust/frb_generated.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:integration_test/integration_test.dart';

import '../test/support/fakes.dart';

const password = 'tabby-mortal-cradle-ostrich-unworn-salad';
const otherPassword = 'walnut-orbit-kettle-sunday-marble';

class Rig {
  final dir = Directory.systemTemp.createTempSync('rvault-e2e');
  final documents = FakeDocuments()
    ..chosen = const VaultDocument(uri: 'content://e2e', name: 'e2e.rvault');
  final settings = FakeSettings();
  final biometrics = FakeBiometrics()..available = BiometricStatus.unavailable;
  final clipboard = FakeClipboard();
  final opener = FakeUrlOpener();
  late final SessionCubit session;

  Future<void> launch(WidgetTester tester) async {
    final di = GetIt.asNewInstance();
    setupDependencies(di);
    di.allowReassignment = true;
    di.registerSingleton<VaultDocuments>(documents);
    di.registerSingleton<SettingsStore>(settings);
    di.registerSingleton<BiometricStore>(biometrics);
    di.registerSingleton<SecureClipboard>(clipboard);
    di.registerSingleton<UrlOpener>(opener);
    di.registerSingleton<AppDirs>(FakeDirs(dir));
    session = di<SessionCubit>();
    await di<SettingsCubit>().load();
    await session.start();
    await tester.pumpWidget(
      RvaultApp(router: di(), session: session, settings: di<SettingsCubit>()),
    );
    await tester.pumpAndSettle();
  }

  Future<List<String>> titlesIn(Uint8List bytes, String pw) async {
    final copy = Directory.systemTemp.createTempSync('rvault-e2e-check');
    final file = File('${copy.path}/vault.rvault')..writeAsBytesSync(bytes);
    final vault = await BridgeVaultGateway().openWithPassword(
      LocalPaths(vaultPath: file.path, dataDir: copy.path, deviceId: 'check'),
      pw,
    );
    final items = await vault.list(favoritesOnly: false);
    vault.dispose();
    copy.deleteSync(recursive: true);
    return [for (final e in items) e.title];
  }

  Future<Uint8List> otherDeviceAdds(String title) async {
    final copy = Directory.systemTemp.createTempSync('rvault-e2e-other');
    File('${copy.path}/vault.rvault').writeAsBytesSync(documents.remote!);
    final vault = await BridgeVaultGateway().openWithPassword(
      LocalPaths(
        vaultPath: '${copy.path}/vault.rvault',
        dataDir: copy.path,
        deviceId: 'other-device',
      ),
      password,
    );
    await vault.addEntry(
      entry: NewEntry(
        isSecureNote: false,
        title: title,
        username: 'pc',
        password: 'pc-pass',
        urls: const [],
        tags: const [],
        notes: '',
        totpUri: '',
        favorite: false,
        customFields: const [],
      ),
    );
    await vault.save();
    final bytes = await vault.fileBytes();
    vault.dispose();
    copy.deleteSync(recursive: true);
    return bytes;
  }

  void close() => dir.deleteSync(recursive: true);
}

Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() done, {
  String what = 'condition',
}) async {
  final end = DateTime.now().add(const Duration(seconds: 40));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (done()) return;
  }
  final shown = [
    for (final w in tester.widgetList<Text>(find.byType(Text))) w.data,
  ];
  fail('timed out waiting for $what; on screen: $shown');
}

Future<void> waitFor(WidgetTester tester, Finder finder) => pumpUntil(
  tester,
  () => finder.evaluate().isNotEmpty,
  what: finder.toString(),
);

Future<void> waitGone(WidgetTester tester, Finder finder) =>
    pumpUntil(tester, () => finder.evaluate().isEmpty, what: 'no $finder');

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<void> createVault(WidgetTester tester, Rig rig) async {
  await rig.launch(tester);
  await tester.tap(find.text('Tạo vault mới'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, password);
  await tester.enterText(find.byType(TextField).last, password);
  await tester.tap(find.widgetWithText(FilledButton, 'Tạo'));
  await waitFor(tester, find.text('Vault chưa có mục nào'));
}

Future<void> goBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

Future<void> addEntry(
  WidgetTester tester,
  String title, {
  String username = 'alice',
  String? totp,
}) async {
  await tapKey(tester, 'add-entry');
  await tester.enterText(find.byKey(const Key('field-title')), title);
  await tester.enterText(find.byKey(const Key('field-username')), username);
  await tapKey(tester, 'generate-password');
  await pumpUntil(
    tester,
    () =>
        tester
            .widget<FilledButton>(find.byKey(const Key('use-generated')))
            .onPressed !=
        null,
    what: 'a generated password',
  );
  await tapKey(tester, 'use-generated');
  if (totp != null) {
    await tester.scrollUntilVisible(
      find.byKey(const Key('field-totp')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byKey(const Key('field-totp')), totp);
  }
  await tester.tap(find.byKey(const Key('save-entry')));
  await waitFor(tester, find.text(title));
  await tester.pumpAndSettle();
}

Future<void> lock(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Khóa'));
  await waitFor(tester, find.widgetWithText(FilledButton, 'Mở khóa'));
}

Future<void> unlockWith(WidgetTester tester, String pw) async {
  await tester.enterText(find.byType(TextField), pw);
  await tester.tap(find.widgetWithText(FilledButton, 'Mở khóa'));
}

void comeBack(WidgetTester tester) {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(RustLib.init);

  late Rig rig;
  setUp(() => rig = Rig());
  tearDown(() => rig.close());

  testWidgets('creating a vault in the app puts a real file on Drive', (
    tester,
  ) async {
    await createVault(tester, rig);

    expect(find.text('Vault chưa có mục nào'), findsOneWidget);
    expect(rig.documents.remote, isNotEmpty);
    expect(rig.settings.hasPending, isFalse);
    expect(await rig.titlesIn(rig.documents.remote!, password), isEmpty);
  });

  testWidgets('an entry with a generated password can be revealed and copied', (
    tester,
  ) async {
    await createVault(tester, rig);
    await addEntry(tester, 'Mail');

    await tester.tap(find.text('Mail'));
    await tester.pumpAndSettle();
    expect(find.text('••••••••'), findsOneWidget);
    await tapKey(tester, 'toggle-password');
    expect(find.text('••••••••'), findsNothing);
    await tapKey(tester, 'copy-password');

    expect(rig.clipboard.copies.single.length, 20);
    expect(await rig.titlesIn(rig.documents.remote!, password), ['Mail']);
  });

  testWidgets('a TOTP entry shows a six digit code that counts down', (
    tester,
  ) async {
    await createVault(tester, rig);
    await addEntry(
      tester,
      'Github',
      totp: 'otpauth://totp/test?secret=JBSWY3DPEHPK3PXP',
    );

    await tester.tap(find.text('Github'));
    final code = find.byWidgetPredicate(
      (w) => w is Text && RegExp(r'^\d{6}$').hasMatch(w.data ?? ''),
    );
    await waitFor(tester, code);
    final first = (tester.widget(code) as Text).data;
    await pumpUntil(
      tester,
      () =>
          code.evaluate().isNotEmpty &&
          (tester.widget(code) as Text).data != first,
      what: 'the code to change within 31 s',
    );
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('lock, a wrong password, then the right one keeps every entry', (
    tester,
  ) async {
    await createVault(tester, rig);
    await addEntry(tester, 'Mail');
    await addEntry(tester, 'Bank', username: 'bob');

    await lock(tester);
    await unlockWith(tester, 'not-the-password');
    await waitFor(tester, find.text('Sai password, hoặc file bị hỏng'));
    await unlockWith(tester, password);
    await waitFor(tester, find.text('Bank'));
    expect(find.text('Mail'), findsOneWidget);
  });

  testWidgets('the fingerprint key opens the real vault without Argon2', (
    tester,
  ) async {
    rig.biometrics.available = BiometricStatus.available;
    await createVault(tester, rig);
    await addEntry(tester, 'Mail');
    await tester.tap(find.widgetWithText(TextButton, 'Bật'));
    await tester.pumpAndSettle();
    expect(rig.biometrics.stored, hasLength(32));

    await lock(tester);
    await tester.tap(find.text('Dùng vân tay / khuôn mặt'));
    await waitFor(tester, find.text('Mail'));
  });

  testWidgets('search, edit and delete work on the saved vault', (
    tester,
  ) async {
    await createVault(tester, rig);
    await addEntry(tester, 'Mail');
    await addEntry(tester, 'Bank', username: 'bob');

    await tester.enterText(find.byKey(const Key('search')), 'ban');
    await tester.pumpAndSettle();
    expect(find.text('Mail'), findsNothing);
    await tester.enterText(find.byKey(const Key('search')), '');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mail'));
    await tester.pumpAndSettle();
    await tapKey(tester, 'edit-entry');
    await tester.enterText(find.byKey(const Key('field-title')), 'Mail 2');
    await tester.tap(find.byKey(const Key('save-entry')));
    await waitFor(tester, find.byKey(const Key('edit-entry')));
    await tester.pumpAndSettle();
    await goBack(tester);
    await waitFor(tester, find.text('Mail 2'));

    await tester.tap(find.text('Bank'));
    await tester.pumpAndSettle();
    await tapKey(tester, 'delete-entry');
    await tester.tap(find.widgetWithText(TextButton, 'Xóa'));
    await waitGone(tester, find.text('Bank'));
    await tester.pumpAndSettle();
    expect(await rig.titlesIn(rig.documents.remote!, password), ['Mail 2']);
  });

  testWidgets(
    'the new master password opens the vault and the old one does not',
    (tester) async {
      await createVault(tester, rig);
      await addEntry(tester, 'Mail');
      await tapKey(tester, 'open-settings');
      await tapKey(tester, 'change-password');
      await tester.enterText(
        find.byKey(const Key('new-password')),
        otherPassword,
      );
      await tester.enterText(
        find.byKey(const Key('repeat-password')),
        otherPassword,
      );
      await tester.tap(find.byKey(const Key('confirm-password')));
      await waitFor(tester, find.text('Đã đổi master password'));
      await goBack(tester);

      await lock(tester);
      await unlockWith(tester, password);
      await waitFor(tester, find.text('Sai password, hoặc file bị hỏng'));
      await unlockWith(tester, otherPassword);
      await waitFor(tester, find.text('Mail'));
      expect(await rig.titlesIn(rig.documents.remote!, otherPassword), [
        'Mail',
      ]);
    },
  );

  testWidgets('an entry added on another device arrives when the app returns', (
    tester,
  ) async {
    await createVault(tester, rig);
    await addEntry(tester, 'Local');
    rig.documents.remote = await rig.otherDeviceAdds('From the PC');

    comeBack(tester);
    await waitFor(tester, find.text('From the PC'));

    expect(find.text('Đã gộp 1 thay đổi từ Drive'), findsOneWidget);
    expect(find.text('Local'), findsOneWidget);
  });

  testWidgets('an edit made offline reaches Drive once it is back', (
    tester,
  ) async {
    await createVault(tester, rig);
    rig.documents.offline = true;
    await addEntry(tester, 'Offline entry');
    await waitFor(tester, find.textContaining('Chưa đọc được Drive'));
    expect(rig.settings.hasPending, isTrue);
    rig.documents.offline = false;

    comeBack(tester);
    await waitGone(tester, find.textContaining('Chưa đọc được Drive'));

    expect(rig.settings.hasPending, isFalse);
    expect(await rig.titlesIn(rig.documents.remote!, password), [
      'Offline entry',
    ]);
  });

  testWidgets('settings: the language switches and is saved', (tester) async {
    await createVault(tester, rig);

    await tapKey(tester, 'open-settings');
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(rig.settings.stored.locale, const Locale('en'));
  });
}
