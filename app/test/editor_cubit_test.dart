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
      ),
    );
    registerFallbackValue(
      const EntryEdit(
        title: '',
        username: '',
        urls: [],
        tags: [],
        favorite: false,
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
}
