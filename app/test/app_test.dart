import 'package:app/src/features/session/vault_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

void main() {
  late AppHarness app;

  setUp(() => app = AppHarness());

  testWidgets('shows Vietnamese even on a phone set to English', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    app.noVault();

    await app.pump(tester);

    expect(find.text('Tạo vault mới'), findsOneWidget);
  });

  testWidgets('shows English when the app locale is English', (tester) async {
    app.noVault();

    await app.pump(tester, locale: const Locale('en'));

    expect(find.text('Create a new vault'), findsOneWidget);
  });

  testWidgets('a wrong password stays on the unlock screen', (tester) async {
    await app.pump(tester);

    await tester.enterText(find.byType(TextField), 'typo');
    await app.submit(tester, 'Mở khóa');

    expect(find.text('Sai password, hoặc file bị hỏng'), findsOneWidget);
  });

  testWidgets('the right password opens the vault', (tester) async {
    await app.pump(tester);

    await app.unlock(tester);

    expect(find.byTooltip('Khóa'), findsOneWidget);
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
    await app.submit(tester, 'Tạo');
  }

  testWidgets('two different passwords create nothing', (tester) async {
    app.noVault();
    await app.pump(tester);

    await fillNewPassword(tester, 'long-enough-one', 'long-enough-two');

    expect(find.text('Hai lần nhập không khớp'), findsOneWidget);
    verifyNever(() => app.repository.create(any()));
  });

  testWidgets('a too weak master password is refused', (tester) async {
    app.noVault();
    await app.pump(tester);

    await fillNewPassword(tester, 'short', 'short');

    expect(find.textContaining('Password quá yếu'), findsOneWidget);
    verifyNever(() => app.repository.create(any()));
  });

  testWidgets('a new vault opens and reports a failed upload', (tester) async {
    app.noVault();
    await app.pump(tester);
    // create() is what makes the vault known from then on
    when(() => app.repository.create(any())).thenAnswer((_) async {
      return Opened(fakeSession(), CloudProblem.uploadFailed);
    });

    await fillNewPassword(tester, 'long-enough-one', 'long-enough-one');

    expect(find.byTooltip('Khóa'), findsOneWidget);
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
    app.now = app.now.add(away);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  testWidgets('coming back after 31 s shows the unlock screen', (tester) async {
    await app.pump(tester);
    await app.unlock(tester);

    background(tester, const Duration(seconds: 31));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Mở khóa'), findsOneWidget);
  });

  testWidgets('a short app switch stays unlocked', (tester) async {
    await app.pump(tester);
    await app.unlock(tester);

    background(tester, const Duration(seconds: 10));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Khóa'), findsOneWidget);
  });

  testWidgets('an untouched app locks after five minutes', (tester) async {
    await app.pump(tester);
    await app.unlock(tester);

    app.now = app.now.add(const Duration(minutes: 6));
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Mở khóa'), findsOneWidget);
  });

  testWidgets('touching the screen restarts the idle timer', (tester) async {
    await app.pump(tester);
    await app.unlock(tester);

    app.now = app.now.add(const Duration(minutes: 4));
    await tester.tap(find.text('rvault'));
    app.now = app.now.add(const Duration(minutes: 4));
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Khóa'), findsOneWidget);
  });

  testWidgets('a 15 second limit locks after 20 s away', (tester) async {
    await app.settings.update(
      app.settings.state.copyWith(backgroundLimit: const Duration(seconds: 15)),
    );
    await app.pump(tester);
    await app.unlock(tester);

    background(tester, const Duration(seconds: 20));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Mở khóa'), findsOneWidget);
  });
}
