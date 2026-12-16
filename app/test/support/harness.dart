import 'package:app/src/app/rvault_app.dart';
import 'package:app/src/core/bridge/core_info.dart';
import 'package:app/src/core/bridge/vault_gateway.dart';
import 'package:app/src/core/di/di.dart';
import 'package:app/src/core/native/biometric_store.dart';
import 'package:app/src/core/native/device.dart';
import 'package:app/src/core/native/url_opener.dart';
import 'package:app/src/core/native/vault_documents.dart';
import 'package:app/src/core/settings/settings_cubit.dart';
import 'package:app/src/features/session/session_cubit.dart';
import 'package:app/src/features/session/vault_repository.dart';
import 'package:app/src/rust/api/types.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:mocktail/mocktail.dart';

import 'fakes.dart';

class MockRepository extends Mock implements VaultRepository {}

class AppHarness {
  AppHarness({List<EntryItem> items = const []}) {
    vault = fakeSession(items: items);
    registerFallbackValue(DateTime(2000));
    registerFallbackValue(FakeSession());
    when(() => repository.save(any())).thenAnswer((_) async => null);
    when(repository.document).thenAnswer(
      (_) async => const VaultDocument(uri: 'content://v', name: 'my.rvault'),
    );
    when(repository.lastPassword).thenAnswer((_) async => null);
    when(() => repository.markPassword(any())).thenAnswer((_) async {});
    when(() => repository.unlockWithPassword(any())).thenAnswer((call) async {
      if (call.positionalArguments.first != 'right') throw wrongPassword;
      return Opened(vault);
    });
    when(() => repository.sync(any()))
        .thenAnswer((_) async => const SyncResult(0, null));
    when(() => repository.relink(any()))
        .thenAnswer((_) async => const SyncResult(0, null));
    when(() => repository.changePassword(any(), any()))
        .thenAnswer((_) async => null);
    when(() => repository.mergeCopy(any()))
        .thenAnswer((_) async => const MergeOutcome(0, null));
    when(() => repository.restoreBackup(any(), any()))
        .thenAnswer((_) async => null);
    when(
      () => repository.create(any()),
    ).thenAnswer((_) async => Opened(fakeSession(), CloudProblem.uploadFailed));
  }

  final repository = MockRepository();
  final gateway = FakeGateway();
  final fakeSettings = FakeSettings();
  late final SettingsCubit settings = SettingsCubit(fakeSettings);
  final clipboard = FakeClipboard();
  final opener = FakeUrlOpener();
  late final FakeSession vault;
  DateTime now = DateTime(2026, 6, 1, 10);
  late SessionCubit session;

  void noVault() => when(repository.document).thenAnswer((_) async => null);

  Future<void> pump(WidgetTester tester, {Locale? locale}) async {
    final di = GetIt.asNewInstance();
    setupDependencies(di);
    di.allowReassignment = true;
    di.registerSingleton<CoreInfo>(FakeCoreInfo());
    di.registerSingleton<VaultGateway>(gateway);
    di.registerSingleton<SecureClipboard>(clipboard);
    di.registerSingleton<UrlOpener>(opener);
    final biometrics = FakeBiometrics()
      ..available = BiometricStatus.unavailable;
    session = SessionCubit(repository, biometrics, settings, now: () => now);
    di.registerSingleton(session);
    di.registerSingleton(settings);
    if (locale != null) {
      await settings.update(settings.state.copyWith(locale: locale));
    }
    await session.start();

    await tester.pumpWidget(
      RvaultApp(router: di(), session: session, settings: settings),
    );
    await tester.pumpAndSettle();
  }

  void background(WidgetTester tester, Duration away) {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    now = now.add(away);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  Future<void> submit(WidgetTester tester, String button) async {
    await tester.tap(find.widgetWithText(FilledButton, button));
    await tester.pumpAndSettle();
  }

  Future<void> unlock(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField), 'right');
    await submit(tester, 'Mở khóa');
  }
}
