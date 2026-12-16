import 'package:app/src/features/session/vault_repository.dart';
import 'package:app/src/rust/api/types.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

void main() {
  final mail = entryItem('1', 'Mail');
  final bank = entryItem('2', 'Bank');
  late List<EntryItem> shared;
  late AppHarness app;

  setUp(() {
    shared = [mail];
    app = AppHarness(items: shared);
  });

  Future<void> unlocked(WidgetTester tester) async {
    await app.pump(tester);
    await app.unlock(tester);
  }

  Future<void> comeBack(WidgetTester tester) async {
    app.background(tester, const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  testWidgets('coming back pulls Drive changes and reloads the list', (
    tester,
  ) async {
    when(() => app.repository.sync(any())).thenAnswer((_) async {
      shared.add(bank);
      return const SyncResult(2, null);
    });
    await unlocked(tester);
    expect(find.text('Bank'), findsNothing);

    await comeBack(tester);

    expect(find.text('Bank'), findsOneWidget);
    expect(find.text('Đã gộp 2 thay đổi từ Drive'), findsOneWidget);
  });

  testWidgets('nothing new shows no notice', (tester) async {
    await unlocked(tester);

    await comeBack(tester);

    verify(() => app.repository.sync(any())).called(1);
    expect(find.textContaining('Đã gộp'), findsNothing);
  });

  testWidgets('the notice can be dismissed', (tester) async {
    when(() => app.repository.sync(any()))
        .thenAnswer((_) async => const SyncResult(2, null));
    await unlocked(tester);
    await comeBack(tester);

    await tester.tap(find.byKey(const Key('dismiss-merged')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Đã gộp'), findsNothing);
  });

  testWidgets('a locked app does not sync when it comes back', (tester) async {
    await unlocked(tester);

    app.background(tester, const Duration(seconds: 31));
    await tester.pumpAndSettle();

    verifyNever(() => app.repository.sync(any()));
  });

  testWidgets('a failed upload says it will be retried', (tester) async {
    when(
      () => app.repository.sync(any()),
    ).thenAnswer((_) async => const SyncResult(0, CloudProblem.uploadFailed));
    await unlocked(tester);

    await comeBack(tester);

    expect(find.textContaining('sẽ thử lại'), findsOneWidget);
  });

  testWidgets('a lost permission offers to pick the file again', (
    tester,
  ) async {
    when(
      () => app.repository.sync(any()),
    ).thenAnswer((_) async => const SyncResult(0, CloudProblem.permissionLost));
    await unlocked(tester);
    await comeBack(tester);
    expect(find.textContaining('thu hồi quyền'), findsOneWidget);

    await tester.tap(find.byKey(const Key('relink')));
    await tester.pumpAndSettle();

    verify(() => app.repository.relink(any())).called(1);
    expect(find.textContaining('thu hồi quyền'), findsNothing);
  });
}
