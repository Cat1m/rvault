import 'package:app/src/features/session/vault_repository.dart';
import 'package:app/src/rust/api/types.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

void main() {
  late AppHarness app;
  final mail = entryItem('1', 'Mail', username: 'alice');

  setUp(() {
    app = AppHarness(items: [mail]);
    stubEntry(app.vault, mail, password: 's3cret-pw');
  });

  Future<void> openSettings(WidgetTester tester) async {
    await app.pump(tester);
    await app.unlock(tester);
    await tester.tap(find.byKey(const Key('open-settings')));
    await tester.pumpAndSettle();
  }

  testWidgets('the page shows the current limits', (tester) async {
    await openSettings(tester);

    expect(find.text('Cài đặt'), findsOneWidget);
    expect(find.text('5 phút'), findsOneWidget);
    expect(find.text('14 ngày'), findsOneWidget);
  });

  testWidgets('choosing 10 minutes of idle time is kept', (tester) async {
    await openSettings(tester);

    await tester.tap(find.byKey(const Key('idle-limit')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10 phút').last);
    await tester.pumpAndSettle();

    expect(app.settings.state.idleLimit, const Duration(minutes: 10));
    expect(app.fakeSettings.stored.idleLimit, const Duration(minutes: 10));
  });

  testWidgets('switching the language changes the screen at once', (
    tester,
  ) async {
    await openSettings(tester);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('the copy timer from the settings is used by the detail page', (
    tester,
  ) async {
    await app.settings.update(
      app.settings.state.copyWith(clipboardClear: const Duration(seconds: 60)),
    );
    await app.pump(tester);
    await app.unlock(tester);
    await tester.tap(find.text('Mail'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('copy-password')));
    await tester.pumpAndSettle();

    expect(app.clipboard.clearAfter, const Duration(seconds: 60));
    expect(find.text('Đã sao chép, sẽ xóa sau 60 giây'), findsOneWidget);
  });

  group('change master password', () {
    Future<void> openDialog(WidgetTester tester) async {
      await openSettings(tester);
      await tester.tap(find.byKey(const Key('change-password')));
      await tester.pumpAndSettle();
    }

    Future<void> submit(
      WidgetTester tester,
      String first,
      String second, {
      String current = 'current-pw',
    }) async {
      await tester.enterText(
        find.byKey(const Key('current-password')),
        current,
      );
      await tester.enterText(find.byKey(const Key('new-password')), first);
      await tester.enterText(find.byKey(const Key('repeat-password')), second);
      await tester.tap(find.byKey(const Key('confirm-password')));
      await tester.pumpAndSettle();
    }

    testWidgets('two different entries change nothing', (tester) async {
      await openDialog(tester);

      await submit(tester, 'long-enough-one', 'long-enough-two');

      expect(find.text('Hai lần nhập không khớp'), findsOneWidget);
      verifyNever(() => app.repository.changePassword(any(), any()));
    });

    testWidgets('a too weak password is refused', (tester) async {
      await openDialog(tester);

      await submit(tester, 'short', 'short');

      expect(find.textContaining('Password quá yếu'), findsOneWidget);
      verifyNever(() => app.repository.changePassword(any(), any()));
    });

    testWidgets('a good password is changed and confirmed', (tester) async {
      await openDialog(tester);

      await submit(tester, 'long-enough-one', 'long-enough-one');

      verify(() => app.repository.changePassword(any(), 'long-enough-one'))
          .called(1);
      expect(find.text('Đã đổi master password'), findsOneWidget);
    });

    testWidgets(
      'a wrong current password keeps the dialog and changes nothing',
      (tester) async {
        when(() => app.vault.checkPassword(password: 'guess'))
            .thenAnswer((_) async => false);
        await openDialog(tester);

        await submit(
          tester,
          'long-enough-one',
          'long-enough-one',
          current: 'guess',
        );

        expect(
          find.text('Master password hiện tại không đúng'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('confirm-password')), findsOneWidget);
        verifyNever(() => app.repository.changePassword(any(), any()));
      },
    );

    testWidgets('the current password is checked only after the cheap checks', (
      tester,
    ) async {
      await openDialog(tester);

      await submit(tester, 'long-enough-one', 'long-enough-two');

      verifyNever(
        () => app.vault.checkPassword(password: any(named: 'password')),
      );
    });

    testWidgets('without Drive it says a connection is needed', (tester) async {
      when(() => app.repository.changePassword(any(), any()))
          .thenThrow(const CloudUnreachable());
      await openDialog(tester);

      await submit(tester, 'long-enough-one', 'long-enough-one');

      expect(
        find.text('Cần kết nối Drive để đổi master password'),
        findsOneWidget,
      );
    });

    testWidgets('a failed upload warns that it is not on Drive yet', (
      tester,
    ) async {
      when(() => app.repository.changePassword(any(), any()))
          .thenAnswer((_) async => CloudProblem.uploadFailed);
      await openDialog(tester);

      await submit(tester, 'long-enough-one', 'long-enough-one');

      expect(find.textContaining('Chưa tải lên Drive được'), findsOneWidget);
    });
  });

  group('merge another file', () {
    Future<void> merge(WidgetTester tester) async {
      await openSettings(tester);
      await tester.tap(find.byKey(const Key('merge-copy')));
      await tester.pumpAndSettle();
    }

    testWidgets('reports how many changes it brought', (tester) async {
      when(() => app.repository.mergeCopy(any()))
          .thenAnswer((_) async => const MergeOutcome(3, null));

      await merge(tester);

      expect(find.text('Đã gộp 3 thay đổi'), findsOneWidget);
    });

    testWidgets('says when there was nothing new', (tester) async {
      await merge(tester);

      expect(find.text('Không có gì mới trong file này'), findsOneWidget);
    });

    testWidgets('a file from another vault is explained', (tester) async {
      when(() => app.repository.mergeCopy(any())).thenThrow(wrongPassword);

      await merge(tester);

      expect(
        find.text('File này không phải bản sao của vault này'),
        findsOneWidget,
      );
    });

    testWidgets('cancelling the picker shows nothing', (tester) async {
      when(() => app.repository.mergeCopy(any())).thenAnswer((_) async => null);

      await merge(tester);

      expect(find.byType(SnackBar), findsNothing);
    });
  });

  group('backups', () {
    final backup = BackupItem(
      path: '/b/1.rvault',
      takenAt: DateTime(2026, 6, 1, 9, 30).millisecondsSinceEpoch,
      size: BigInt.from(2048),
    );

    Future<void> openBackups(WidgetTester tester) async {
      await openSettings(tester);
      await tester.tap(find.byKey(const Key('open-backups')));
      await tester.pumpAndSettle();
    }

    testWidgets('an empty list says so', (tester) async {
      await openBackups(tester);

      expect(find.text('Chưa có bản sao lưu nào'), findsOneWidget);
    });

    testWidgets('restoring asks first, then restores and saves', (
      tester,
    ) async {
      when(app.vault.listBackups).thenAnswer((_) async => [backup]);
      await openBackups(tester);
      expect(find.text('01/06/2026 09:30'), findsOneWidget);
      expect(find.text('2 KB'), findsOneWidget);

      await tester.tap(find.byKey(const Key('restore-0')));
      await tester.pumpAndSettle();
      verifyNever(() => app.repository.restoreBackup(any(), any()));
      await tester.tap(find.widgetWithText(TextButton, 'Khôi phục'));
      await tester.pumpAndSettle();

      verify(() => app.repository.restoreBackup(any(), '/b/1.rvault'))
          .called(1);
      expect(find.text('Đã khôi phục'), findsOneWidget);
    });
  });
}
