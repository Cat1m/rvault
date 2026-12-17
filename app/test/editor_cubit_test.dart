import 'package:app/src/features/entries/editor_cubit.dart';
import 'package:app/src/features/entries/editor_state.dart';
import 'package:app/src/features/entries/entry_form.dart';
import 'package:app/src/rust/api/types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

void main() {
  late FakeSession session;
  late int persisted;
  late Object? persistFailure;
  late EditorCubit cubit;

  const form = EntryForm(
    title: 'Mail',
    username: 'alice',
    password: 'pw',
    urls: 'https://a.example, https://b.example\nc.example',
    tags: 'work, mail',
    notes: 'note',
    favorite: true,
  );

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
    session = fakeSession();
    persisted = 0;
    persistFailure = null;
    when(() => session.addEntry(entry: any(named: 'entry')))
        .thenAnswer((_) async => 'new-id');
    when(
      () => session.updateEntry(
        id: any(named: 'id'),
        edit: any(named: 'edit'),
      ),
    ).thenAnswer((_) async => true);
    when(() => session.deleteEntry(id: any(named: 'id')))
        .thenAnswer((_) async {});
    cubit = EditorCubit(session, () async {
      persisted++;
      if (persistFailure case final failure?) throw failure;
    });
  });
  tearDown(() => cubit.close());

  NewEntry added() =>
      verify(() => session.addEntry(entry: captureAny(named: 'entry')))
              .captured
              .single
          as NewEntry;

  test('adding puts the entry in the vault and then persists', () async {
    await cubit.save(form);

    final entry = added();
    expect(
      (entry.title, entry.username, entry.password),
      ('Mail', 'alice', 'pw'),
    );
    expect(entry.favorite, isTrue);
    expect(persisted, 1);
    expect(cubit.state, const EditorState.saved());
  });

  test('addresses and tags are split on commas and new lines', () async {
    await cubit.save(form);

    final entry = added();
    expect(entry.urls, ['https://a.example', 'https://b.example', 'c.example']);
    expect(entry.tags, ['work', 'mail']);
  });

  test('an empty title is refused and nothing is saved', () async {
    await cubit.save(const EntryForm(title: '  '));

    expect(cubit.state, const EditorState.failed(EditorError.titleRequired));
    verifyNever(() => session.addEntry(entry: any(named: 'entry')));
    expect(persisted, 0);
  });

  test('an invalid TOTP link is reported', () async {
    when(() => session.addEntry(entry: any(named: 'entry'))).thenThrow(
      const BridgeError(kind: ErrorKind.invalidInput, message: 'otpauth'),
    );

    await cubit.save(const EntryForm(title: 'x', totpUri: 'nonsense'));

    expect(cubit.state, const EditorState.failed(EditorError.invalidTotp));
  });

  test('editing sends no password when the field is left empty', () async {
    cubit = EditorCubit(session, () async => persisted++, id: '1');

    await cubit.save(const EntryForm(title: 'Mail'));

    final edit =
        verify(
              () => session.updateEntry(
                id: '1',
                edit: captureAny(named: 'edit'),
              ),
            ).captured.single
            as EntryEdit;
    expect(edit.password, isNull);
    expect(edit.totpUri, isNull);
    expect(persisted, 1);
  });

  test('editing with a new password sends it', () async {
    cubit = EditorCubit(session, () async => persisted++, id: '1');

    await cubit.save(const EntryForm(title: 'Mail', password: 'new-pw'));

    final edit =
        verify(
              () => session.updateEntry(
                id: '1',
                edit: captureAny(named: 'edit'),
              ),
            ).captured.single
            as EntryEdit;
    expect(edit.password, 'new-pw');
  });

  test('an edit that changes nothing is not persisted', () async {
    when(
      () => session.updateEntry(
        id: any(named: 'id'),
        edit: any(named: 'edit'),
      ),
    ).thenAnswer((_) async => false);
    cubit = EditorCubit(session, () async => persisted++, id: '1');

    await cubit.save(const EntryForm(title: 'Mail'));

    expect(persisted, 0);
    expect(cubit.state, const EditorState.saved());
  });

  test('a failed save then a retry does not add a duplicate', () async {
    persistFailure = Exception('disk full');
    await cubit.save(form);
    expect(cubit.state, const EditorState.failed(EditorError.saveFailed));

    persistFailure = null;
    await cubit.save(form);

    verify(() => session.addEntry(entry: any(named: 'entry'))).called(1);
    verify(
      () => session.updateEntry(
        id: 'new-id',
        edit: any(named: 'edit'),
      ),
    ).called(1);
    expect(cubit.state, const EditorState.saved());
  });

  test('a retry persists even when the core sees no change', () async {
    persistFailure = Exception('disk full');
    cubit = EditorCubit(session, () async {
      persisted++;
      if (persistFailure case final failure?) throw failure;
    }, id: '1');
    await cubit.save(const EntryForm(title: 'Mail'));
    when(
      () => session.updateEntry(
        id: any(named: 'id'),
        edit: any(named: 'edit'),
      ),
    ).thenAnswer((_) async => false);

    persistFailure = null;
    await cubit.save(const EntryForm(title: 'Mail'));

    expect(persisted, 2);
    expect(cubit.state, const EditorState.saved());
  });

  test('deleting removes the entry and then persists', () async {
    cubit = EditorCubit(session, () async => persisted++, id: '1');

    await cubit.delete();

    verify(() => session.deleteEntry(id: '1')).called(1);
    expect(persisted, 1);
    expect(cubit.state, const EditorState.saved());
  });

  test(
    'prefill loads the fields but never the password or TOTP secret',
    () async {
      final item = entryItem('1', 'Mail', username: 'alice', tags: ['work']);
      stubEntry(session, item, password: 's3cret', notes: 'note');
      cubit = EditorCubit(session, () async {}, id: '1');

      final prefilled = await cubit.prefill();

      expect(prefilled.title, 'Mail');
      expect(prefilled.notes, 'note');
      expect(prefilled.tags, 'work');
      expect(prefilled.password, isEmpty);
      expect(prefilled.totpUri, isEmpty);
    },
  );

  EntryEdit edited() =>
      verify(
            () => session.updateEntry(
              id: '1',
              edit: captureAny(named: 'edit'),
            ),
          ).captured.single
          as EntryEdit;

  group('clearing', () {
    setUp(() => cubit = EditorCubit(session, () async => persisted++, id: '1'));

    test('clearing the password sends an empty string', () async {
      await cubit.save(const EntryForm(title: 'Mail', clearPassword: true));

      expect(edited().password, '');
    });

    test('clearing the TOTP sends an empty string', () async {
      await cubit.save(const EntryForm(title: 'Mail', clearTotp: true));

      expect(edited().totpUri, '');
    });

    test('an empty password without clear still keeps it', () async {
      await cubit.save(const EntryForm(title: 'Mail'));

      expect(edited().password, isNull);
    });

    test('clear wins over text left in the field', () async {
      await cubit.save(
        const EntryForm(title: 'Mail', password: 'typed', clearPassword: true),
      );

      expect(edited().password, '');
    });
  });

  group('custom fields', () {
    const pin = CustomFieldInput(name: 'PIN', value: '4921', hidden: true);

    test('are sent whole when adding', () async {
      await cubit.save(const EntryForm(title: 'Bank', customFields: [pin]));

      expect(added().customFields, [pin]);
    });

    test('are sent whole when editing, so removed rows disappear', () async {
      cubit = EditorCubit(session, () async => persisted++, id: '1');

      await cubit.save(const EntryForm(title: 'Bank'));

      expect(edited().customFields, isEmpty);
    });

    test('rows with no name and no value are dropped', () async {
      const blank = CustomFieldInput(name: ' ', value: '', hidden: false);

      await cubit.save(
        const EntryForm(title: 'Bank', customFields: [blank, pin]),
      );

      expect(added().customFields, [pin]);
    });

    test('a value without a name is refused before the bridge', () async {
      const nameless = CustomFieldInput(name: '', value: 'x', hidden: false);

      await cubit.save(
        const EntryForm(title: 'Bank', customFields: [nameless]),
      );

      expect(
        cubit.state,
        const EditorState.failed(EditorError.invalidFieldName),
      );
      verifyNever(() => session.addEntry(entry: any(named: 'entry')));
    });

    test('duplicate names are refused before the bridge', () async {
      const other = CustomFieldInput(name: 'pin', value: '1', hidden: false);

      await cubit.save(
        const EntryForm(title: 'Bank', customFields: [pin, other]),
      );

      expect(
        cubit.state,
        const EditorState.failed(EditorError.invalidFieldName),
      );
      verifyNever(() => session.addEntry(entry: any(named: 'entry')));
    });

    test('prefill loads them with their values', () async {
      stubEntry(session, entryItem('1', 'Bank'), customFields: [pin]);
      cubit = EditorCubit(session, () async {}, id: '1');

      final prefilled = await cubit.prefill();

      expect(prefilled.customFields, [pin]);
    });
  });

  test('prefill tells the form whether a password and TOTP exist', () async {
    stubEntry(
      session,
      entryItem('1', 'Mail'),
      password: 'p',
      totp: () => const TotpNow(code: '1', secondsLeft: 1, period: 30),
    );
    cubit = EditorCubit(session, () async {}, id: '1');

    final prefilled = await cubit.prefill();

    expect((prefilled.hasPassword, prefilled.hasTotp), (true, true));
  });
}
