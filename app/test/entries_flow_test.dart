import 'package:app/src/rust/api/types.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

void main() {
  final mail = entryItem(
    '1',
    'Mail',
    username: 'alice',
    tags: ['work'],
    urls: ['https://mail.example.com'],
  );
  final bank = entryItem('2', 'Bank', tags: ['money']);
  late AppHarness app;
  var code = 0;

  setUp(() {
    code = 0;
    app = AppHarness(items: [mail, bank]);
    stubEntry(
      app.vault,
      mail,
      password: 's3cret-pw',
      notes: 'private note',
      totp: () => TotpNow(code: '00000${code++}', secondsLeft: 20, period: 30),
    );
  });

  Future<void> openMail(WidgetTester tester) async {
    await app.pump(tester);
    await app.unlock(tester);
    await tester.tap(find.text('Mail'));
    await tester.pumpAndSettle();
  }

  testWidgets('the list shows titles and usernames after unlock', (
    tester,
  ) async {
    await app.pump(tester);
    await app.unlock(tester);

    expect(find.text('Mail'), findsOneWidget);
    expect(find.text('alice'), findsOneWidget);
    expect(find.text('Bank'), findsOneWidget);
  });

  testWidgets('an empty vault says so', (tester) async {
    app = AppHarness();
    await app.pump(tester);
    await app.unlock(tester);

    expect(find.text('Vault chưa có mục nào'), findsOneWidget);
  });

  testWidgets('typing in the search box narrows the list', (tester) async {
    await app.pump(tester);
    await app.unlock(tester);

    await tester.enterText(find.byKey(const Key('search')), 'ban');
    await tester.pumpAndSettle();

    expect(find.text('Mail'), findsNothing);
    expect(find.text('Bank'), findsOneWidget);
  });

  testWidgets('a search with no match says nothing was found', (tester) async {
    await app.pump(tester);
    await app.unlock(tester);

    await tester.enterText(find.byKey(const Key('search')), 'zzz');
    await tester.pumpAndSettle();

    expect(find.text('Không tìm thấy mục nào'), findsOneWidget);
  });

  testWidgets('choosing a tag filters the list', (tester) async {
    await app.pump(tester);
    await app.unlock(tester);

    await tester.tap(find.widgetWithText(FilterChip, 'money'));
    await tester.pumpAndSettle();

    expect(find.text('Mail'), findsNothing);
    expect(find.text('Bank'), findsOneWidget);
  });

  testWidgets('the password is not in the widget tree until revealed', (
    tester,
  ) async {
    await openMail(tester);
    expect(find.textContaining('s3cret'), findsNothing);

    await tester.tap(find.byKey(const Key('toggle-password')));
    await tester.pumpAndSettle();
    expect(find.text('s3cret-pw'), findsOneWidget);

    await tester.tap(find.byKey(const Key('toggle-password')));
    await tester.pumpAndSettle();
    expect(find.textContaining('s3cret'), findsNothing);
  });

  testWidgets('copying the password tells when it will be cleared', (
    tester,
  ) async {
    await openMail(tester);

    await tester.tap(find.byKey(const Key('copy-password')));
    await tester.pumpAndSettle();

    expect(app.clipboard.copies, ['s3cret-pw']);
    expect(find.text('Đã sao chép, sẽ xóa sau 30 giây'), findsOneWidget);
    expect(find.textContaining('s3cret'), findsNothing);
  });

  testWidgets('the TOTP code is replaced every second', (tester) async {
    await openMail(tester);
    expect(find.text('000000'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(find.text('000000'), findsNothing);
    expect(find.text('000001'), findsOneWidget);
  });

  testWidgets('the link button opens the address', (tester) async {
    await openMail(tester);

    await tester.tap(find.byKey(const Key('open-url-0')));
    await tester.pumpAndSettle();

    expect(app.opener.opened, [Uri.parse('https://mail.example.com')]);
  });

  testWidgets('locking from the detail page returns to the unlock screen', (
    tester,
  ) async {
    await openMail(tester);

    await app.session.lock();
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Mở khóa'), findsOneWidget);
    expect(find.text('Mail'), findsNothing);
  });
}
