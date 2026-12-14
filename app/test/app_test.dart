import 'package:app/src/app/rvault_app.dart';
import 'package:app/src/core/bridge/core_info.dart';
import 'package:app/src/core/bridge/vault_gateway.dart';
import 'package:app/src/core/di/di.dart';
import 'package:app/src/core/native/biometric_store.dart';
import 'package:app/src/core/native/vault_documents.dart';
import 'package:app/src/features/session/session_cubit.dart';
import 'package:app/src/features/session/vault_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

class FakeCoreInfo implements CoreInfo {
  @override
  Future<String> version() async => '9.9.9';
}

class MockRepository extends Mock implements VaultRepository {}

void main() {
  late MockRepository repository;
  late SessionCubit session;
  late DateTime now;

  setUp(() {
    repository = MockRepository();
    now = DateTime(2026, 6, 1, 10);
    when(repository.document).thenAnswer(
      (_) async => const VaultDocument(uri: 'content://v', name: 'my.rvault'),
    );
    when(repository.lastPassword).thenAnswer((_) async => null);
    when(() => repository.markPassword(now)).thenAnswer((_) async {});
    registerFallbackValue(DateTime(2000));
    when(() => repository.markPassword(any())).thenAnswer((_) async {});
    when(() => repository.unlockWithPassword(any())).thenAnswer((call) async {
      if (call.positionalArguments.first != 'right') throw wrongPassword;
      return Opened(fakeSession());
    });
    when(
      () => repository.create(any()),
    ).thenAnswer((_) async => Opened(fakeSession(), CloudProblem.uploadFailed));
  });

  Future<void> pumpApp(WidgetTester tester, {Locale? locale}) async {
    final di = GetIt.asNewInstance();
    setupDependencies(di);
    di.allowReassignment = true;
    di.registerSingleton<CoreInfo>(FakeCoreInfo());
    di.registerSingleton<VaultGateway>(FakeGateway());
    final biometrics = FakeBiometrics()
      ..available = BiometricStatus.unavailable;
    session = SessionCubit(repository, biometrics, now: () => now);
    di.registerSingleton(session);
    await session.start();

    await tester.pumpWidget(
      RvaultApp(
        router: di(),
        session: session,
        locale: locale ?? const Locale('vi'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester, String button) async {
    await tester.tap(find.widgetWithText(FilledButton, button));
    await tester.pumpAndSettle();
  }

  Future<void> unlock(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField), 'right');
    await submit(tester, 'Mở khóa');
  }

  void noVault() => when(repository.document).thenAnswer((_) async => null);

  testWidgets('shows Vietnamese even on a phone set to English', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    noVault();

    await pumpApp(tester);

    expect(find.text('Tạo vault mới'), findsOneWidget);
  });

  testWidgets('shows English when the app locale is English', (tester) async {
    noVault();

    await pumpApp(tester, locale: const Locale('en'));

    expect(find.text('Create a new vault'), findsOneWidget);
  });

  testWidgets('a wrong password stays on the unlock screen', (tester) async {
    await pumpApp(tester);

    await tester.enterText(find.byType(TextField), 'typo');
    await submit(tester, 'Mở khóa');

    expect(find.text('Sai password, hoặc file bị hỏng'), findsOneWidget);
  });

  testWidgets('the right password opens the vault', (tester) async {
    await pumpApp(tester);

    await unlock(tester);

    expect(find.text('Vault đã mở'), findsOneWidget);
    expect(find.text('Lõi 9.9.9'), findsOneWidget);
  });

  Future<void> fillNewPassword(
    WidgetTester tester,
    String first,
    String second,
  ) async {
    await tester.tap(find.text('Tạo vault mới'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, first);
    await tester.enterText(find.byType(TextField).last, second);
    await submit(tester, 'Tạo');
  }

  testWidgets('two different passwords create nothing', (tester) async {
    noVault();
    await pumpApp(tester);

    await fillNewPassword(tester, 'long-enough-one', 'long-enough-two');

    expect(find.text('Hai lần nhập không khớp'), findsOneWidget);
    verifyNever(() => repository.create(any()));
  });

  testWidgets('a too weak master password is refused', (tester) async {
    noVault();
    await pumpApp(tester);

    await fillNewPassword(tester, 'short', 'short');

    expect(find.textContaining('Password quá yếu'), findsOneWidget);
    verifyNever(() => repository.create(any()));
  });

  testWidgets('a new vault opens and reports a failed upload', (tester) async {
    noVault();
    await pumpApp(tester);
    // create() is what makes the vault known from then on
    when(() => repository.create(any())).thenAnswer((_) async {
      return Opened(fakeSession(), CloudProblem.uploadFailed);
    });

    await fillNewPassword(tester, 'long-enough-one', 'long-enough-one');

    expect(find.text('Vault đã mở'), findsOneWidget);
    expect(find.textContaining('Chưa tải lên được'), findsOneWidget);
  });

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

  testWidgets('coming back after 31 s shows the unlock screen', (tester) async {
    await pumpApp(tester);
    await unlock(tester);

    background(tester, const Duration(seconds: 31));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Mở khóa'), findsOneWidget);
  });

  testWidgets('a short app switch stays unlocked', (tester) async {
    await pumpApp(tester);
    await unlock(tester);

    background(tester, const Duration(seconds: 10));
    await tester.pumpAndSettle();

    expect(find.text('Vault đã mở'), findsOneWidget);
  });

  testWidgets('an untouched app locks after five minutes', (tester) async {
    await pumpApp(tester);
    await unlock(tester);

    now = now.add(const Duration(minutes: 6));
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Mở khóa'), findsOneWidget);
  });

  testWidgets('touching the screen restarts the idle timer', (tester) async {
    await pumpApp(tester);
    await unlock(tester);

    now = now.add(const Duration(minutes: 4));
    await tester.tap(find.text('Vault đã mở'));
    now = now.add(const Duration(minutes: 4));
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();

    expect(find.text('Vault đã mở'), findsOneWidget);
  });
}
