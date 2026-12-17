import 'package:app/src/features/entries/detail_cubit.dart';
import 'package:app/src/features/entries/detail_state.dart';
import 'package:app/src/rust/api/types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

void main() {
  final mail = entryItem('1', 'Mail', username: 'alice');
  late FakeSession session;
  late FakeClipboard clipboard;
  late FakeUrlOpener opener;
  late DetailCubit cubit;

  setUp(() {
    session = fakeSession();
    stubEntry(
      session,
      mail,
      password: 's3cret-pw',
      notes: 'private note',
      totp: () => const TotpNow(code: '123456', secondsLeft: 12, period: 30),
    );
    clipboard = FakeClipboard();
    opener = FakeUrlOpener();
    cubit = DetailCubit(session, '1', clipboard, opener);
  });
  tearDown(() => cubit.close());

  DetailLoaded loaded() => cubit.state as DetailLoaded;

  test('loading shows the entry without any secret', () async {
    await cubit.load();

    expect(loaded().detail.item.title, 'Mail');
    expect(loaded().password, isNull);
    expect(loaded().notes, isNull);
    expect(loaded().totp?.code, '123456');
  });

  test('an entry deleted by a merge is reported as missing', () async {
    when(
      () => session.detail(id: '1'),
    ).thenThrow(const BridgeError(kind: ErrorKind.notFound, message: 'gone'));

    await cubit.load();

    expect(cubit.state, const DetailState.missing());
  });

  test('revealing shows the password and hiding drops it again', () async {
    await cubit.load();

    await cubit.togglePassword();
    expect(loaded().password, 's3cret-pw');

    await cubit.togglePassword();
    expect(loaded().password, isNull);
  });

  test('the notes reveal and hide the same way', () async {
    await cubit.load();

    await cubit.toggleNotes();
    expect(loaded().notes, 'private note');

    await cubit.toggleNotes();
    expect(loaded().notes, isNull);
  });

  test('copying the password does not put it in the state', () async {
    await cubit.load();

    await cubit.copyPassword();

    expect(clipboard.copies, ['s3cret-pw']);
    expect(clipboard.clearAfter, const Duration(seconds: 30));
    expect(loaded().password, isNull);
  });

  test('copying the username and the current TOTP code', () async {
    await cubit.load();

    await cubit.copyUsername();
    await cubit.copyTotp();

    expect(clipboard.copies, ['alice', '123456']);
  });

  test('only http and https links are opened', () async {
    await cubit.load();

    expect(await cubit.openUrl('javascript:alert(1)'), isFalse);
    expect(await cubit.openUrl('file:///sdcard/x'), isFalse);
    expect(await cubit.openUrl('https://example.com/a'), isTrue);
    expect(opener.opened, [Uri.parse('https://example.com/a')]);
  });

  test('a bare domain is opened as https', () async {
    await cubit.load();

    await cubit.openUrl('example.com/login');

    expect(opener.opened, [Uri.parse('https://example.com/login')]);
  });

  group('custom fields', () {
    const pin = CustomFieldInput(name: 'PIN', value: '4921', hidden: true);
    const site = CustomFieldInput(name: 'Site', value: 'acme', hidden: false);

    setUp(() {
      stubEntry(session, mail, customFields: [pin, site]);
    });

    test('visible values load, hidden ones stay out of the state', () async {
      await cubit.load();

      expect(loaded().fields, {'Site': 'acme'});
      expect(loaded().detail.customFields.map((f) => f.name), ['PIN', 'Site']);
    });

    test('a hidden field is revealed and hidden again', () async {
      await cubit.load();

      await cubit.toggleField('PIN');
      expect(loaded().fields['PIN'], '4921');

      await cubit.toggleField('PIN');
      expect(loaded().fields.containsKey('PIN'), isFalse);
    });

    test('copying a field does not put it in the state', () async {
      await cubit.load();

      await cubit.copyField('PIN');

      expect(clipboard.copies, ['4921']);
      expect(loaded().fields.containsKey('PIN'), isFalse);
    });
  });

  group('password history', () {
    const old = HistoryItem(password: 'old-pw', replacedAt: 1000);
    const older = HistoryItem(password: 'older-pw', replacedAt: 500);

    setUp(() {
      stubEntry(session, mail, password: 'new-pw', history: [old, older]);
    });

    test('is not loaded until shown', () async {
      await cubit.load();

      expect(loaded().history, isNull);
      expect(loaded().detail.historyCount, 2);
      verifyNever(() => session.passwordHistory(id: any(named: 'id')));
    });

    test('showing loads it and hiding drops it', () async {
      await cubit.load();

      await cubit.toggleHistory();
      expect(loaded().history?.map((h) => h.password), ['old-pw', 'older-pw']);

      await cubit.toggleHistory();
      expect(loaded().history, isNull);
    });

    test('copying an old password uses the secure clipboard', () async {
      await cubit.load();

      await cubit.copyHistory(1);

      expect(clipboard.copies, ['older-pw']);
      expect(clipboard.clearAfter, const Duration(seconds: 30));
      expect(loaded().history, isNull);
    });
  });
}
