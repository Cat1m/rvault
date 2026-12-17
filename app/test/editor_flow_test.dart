import 'package:app/src/features/session/vault_repository.dart';
import 'package:app/src/rust/api/types.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

void main() {
  final mail = entryItem('1', 'Mail', username: 'alice', tags: ['work']);
  late AppHarness app;

  setUpAll(() {
    registerFallbackValue(
      const NewEntry(
        isSecureNote: false,
        title: '',
        username: '',
        password: '',
        urls: [],
        tags: [],
        notes: '',
        totpUri: '',
        favorite: false,
        customFields: [],
      ),
    );
    registerFallbackValue(
      const EntryEdit(
        title: '',
        username: '',
        urls: [],
        tags: [],
        favorite: false,
        customFields: [],
      ),
    );
  });

  setUp(() {
    app = AppHarness(items: [mail]);
    stubEntry(app.vault, mail, password: 's3cret-pw', notes: 'private note');
    when(() => app.vault.addEntry(entry: any(named: 'entry')))
        .thenAnswer((_) async => 'new-id');
    when(
      () => app.vault.updateEntry(
        id: any(named: 'id'),
        edit: any(named: 'edit'),
      ),
    ).thenAnswer((_) async => false);
    when(() => app.vault.deleteEntry(id: any(named: 'id')))
        .thenAnswer((_) async {});
  });

  Future<void> openEditor(WidgetTester tester) async {
    await app.pump(tester);
    await app.unlock(tester);
    await tester.tap(find.byKey(const Key('add-entry')));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('save-entry')));
    await tester.pumpAndSettle();
  }

  testWidgets('a new entry is added, saved and the list is shown again', (
    tester,
  ) async {
    await openEditor(tester);

    await tester.enterText(find.byKey(const Key('field-title')), 'Gmail');
    await tester.enterText(find.byKey(const Key('field-username')), 'me');
    await tester.enterText(find.byKey(const Key('field-password')), 'pw-1');
    await save(tester);

    final entry =
        verify(() => app.vault.addEntry(entry: captureAny(named: 'entry')))
                .captured
                .single
            as NewEntry;
    expect(
      (entry.title, entry.username, entry.password),
      ('Gmail', 'me', 'pw-1'),
    );
    verify(() => app.repository.save(any())).called(1);
    expect(find.byKey(const Key('add-entry')), findsOneWidget);
  });

  testWidgets('saving without a title shows why and saves nothing', (
    tester,
  ) async {
    await openEditor(tester);

    await save(tester);

    expect(find.text('Cần có tiêu đề'), findsOneWidget);
    verifyNever(() => app.vault.addEntry(entry: any(named: 'entry')));
  });

  testWidgets('the generator fills the password field', (tester) async {
    await openEditor(tester);

    await tester.tap(find.byKey(const Key('generate-password')));
    await tester.pumpAndSettle();
    expect(find.text('x' * 20), findsOneWidget);
    await tester.tap(find.byKey(const Key('use-generated')));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(
      find.byKey(const Key('field-password')),
    );
    expect(field.controller!.text, 'x' * 20);
  });

  testWidgets('the strength meter follows what is typed', (tester) async {
    await openEditor(tester);

    await tester.enterText(find.byKey(const Key('field-password')), 'short');
    await tester.pumpAndSettle();
    expect(find.text('Quá yếu'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('field-password')),
      'a-much-longer-passphrase',
    );
    await tester.pumpAndSettle();
    expect(find.text('Mạnh'), findsOneWidget);
  });

  testWidgets('editing starts from the saved fields, never the password', (
    tester,
  ) async {
    await app.pump(tester);
    await app.unlock(tester);
    await tester.tap(find.text('Mail'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('edit-entry')));
    await tester.pumpAndSettle();

    String text(String key) =>
        tester.widget<TextField>(find.byKey(Key(key))).controller!.text;
    expect(text('field-title'), 'Mail');
    expect(text('field-notes'), 'private note');
    expect(text('field-password'), isEmpty);
  });

  testWidgets('an unchanged edit does not touch Drive', (tester) async {
    await app.pump(tester);
    await app.unlock(tester);
    await tester.tap(find.text('Mail'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('edit-entry')));
    await tester.pumpAndSettle();

    await save(tester);

    verifyNever(() => app.repository.save(any()));
    expect(find.byKey(const Key('edit-entry')), findsOneWidget);
  });

  testWidgets('deleting asks first, then removes and returns to the list', (
    tester,
  ) async {
    await app.pump(tester);
    await app.unlock(tester);
    await tester.tap(find.text('Mail'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('delete-entry')));
    await tester.pumpAndSettle();
    verifyNever(() => app.vault.deleteEntry(id: any(named: 'id')));
    await tester.tap(find.widgetWithText(TextButton, 'Xóa'));
    await tester.pumpAndSettle();

    verify(() => app.vault.deleteEntry(id: '1')).called(1);
    verify(() => app.repository.save(any())).called(1);
    expect(find.byKey(const Key('add-entry')), findsOneWidget);
  });

  testWidgets('typing in the form counts as activity', (tester) async {
    await openEditor(tester);

    app.now = app.now.add(const Duration(minutes: 4));
    await tester.enterText(find.byKey(const Key('field-title')), 'Gmail');
    app.now = app.now.add(const Duration(minutes: 4));
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('save-entry')), findsOneWidget);
  });

  testWidgets(
    'saving while Drive is unreachable still closes the form and shows the banner',
    (tester) async {
      when(() => app.repository.save(any()))
          .thenAnswer((_) async => CloudProblem.unreachable);
      await openEditor(tester);
      await tester.enterText(find.byKey(const Key('field-title')), 'Gmail');

      await save(tester);

      expect(find.byKey(const Key('add-entry')), findsOneWidget);
      expect(find.textContaining('Chưa đọc được Drive'), findsOneWidget);
    },
  );

  Future<void> openEdit(WidgetTester tester) async {
    await app.pump(tester);
    await app.unlock(tester);
    await tester.tap(find.text('Mail'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('edit-entry')));
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder finder) =>
      tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
      );

  EntryEdit sentEdit() =>
      verify(
            () => app.vault.updateEntry(
              id: '1',
              edit: captureAny(named: 'edit'),
            ),
          ).captured.single
          as EntryEdit;

  testWidgets('the clear button removes the password on save', (tester) async {
    await openEdit(tester);

    await tester.tap(find.byKey(const Key('clear-password')));
    await tester.pumpAndSettle();
    expect(find.text('Sẽ xóa khi lưu'), findsOneWidget);
    await save(tester);

    expect(sentEdit().password, '');
  });

  testWidgets('pressing clear twice undoes it', (tester) async {
    await openEdit(tester);

    await tester.tap(find.byKey(const Key('clear-password')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('clear-password')));
    await tester.pumpAndSettle();
    await save(tester);

    expect(sentEdit().password, isNull);
  });

  testWidgets('there is nothing to clear on a new entry or a missing secret', (
    tester,
  ) async {
    await openEditor(tester);

    expect(find.byKey(const Key('clear-password')), findsNothing);
    expect(find.byKey(const Key('clear-totp')), findsNothing);
  });

  testWidgets('the clear button for TOTP only shows when there is one', (
    tester,
  ) async {
    await openEdit(tester);

    expect(find.byKey(const Key('clear-password')), findsOneWidget);
    expect(find.byKey(const Key('clear-totp')), findsNothing);
  });

  testWidgets('a custom field is added and sent with the entry', (
    tester,
  ) async {
    await openEditor(tester);

    await tester.enterText(find.byKey(const Key('field-title')), 'Bank');
    await reveal(tester, find.byKey(const Key('add-field')));
    await tester.tap(find.byKey(const Key('add-field')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('field-name-0')), 'PIN');
    await tester.enterText(find.byKey(const Key('field-value-0')), '4921');
    await reveal(tester, find.byKey(const Key('field-hidden-0')));
    await tester.tap(find.byKey(const Key('field-hidden-0')));
    await tester.pumpAndSettle();
    await save(tester);

    final entry =
        verify(() => app.vault.addEntry(entry: captureAny(named: 'entry')))
                .captured
                .single
            as NewEntry;
    expect(entry.customFields.single.name, 'PIN');
    expect(entry.customFields.single.value, '4921');
    expect(entry.customFields.single.hidden, isTrue);
  });

  testWidgets('existing custom fields are filled in and can be removed', (
    tester,
  ) async {
    stubEntry(
      app.vault,
      mail,
      password: 's3cret-pw',
      customFields: const [
        CustomFieldInput(name: 'PIN', value: '4921', hidden: true),
        CustomFieldInput(name: 'Site', value: 'acme', hidden: false),
      ],
    );
    await openEdit(tester);
    await reveal(tester, find.byKey(const Key('field-value-1')));

    String text(String key) =>
        tester.widget<TextField>(find.byKey(Key(key))).controller!.text;
    expect(text('field-name-0'), 'PIN');
    expect(text('field-value-1'), 'acme');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('field-value-0')))
          .obscureText,
      isTrue,
    );

    await reveal(tester, find.byKey(const Key('remove-field-0')));
    await tester.tap(find.byKey(const Key('remove-field-0')));
    await tester.pumpAndSettle();
    await save(tester);

    final fields = sentEdit().customFields;
    expect(fields.map((f) => f.name), ['Site']);
  });

  testWidgets('a field with a duplicate name shows why and saves nothing', (
    tester,
  ) async {
    await openEditor(tester);
    await tester.enterText(find.byKey(const Key('field-title')), 'Bank');
    for (var i = 0; i < 2; i++) {
      await reveal(tester, find.byKey(const Key('add-field')));
      await tester.tap(find.byKey(const Key('add-field')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(Key('field-name-$i')), 'PIN');
    }

    await save(tester);

    expect(
      find.text('Mỗi trường cần một tên và không được trùng tên'),
      findsOneWidget,
    );
    verifyNever(() => app.vault.addEntry(entry: any(named: 'entry')));
  });
}
