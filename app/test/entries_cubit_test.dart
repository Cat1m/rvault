import 'dart:async';

import 'package:app/src/features/entries/entries_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

void main() {
  final mail = entryItem(
    '1',
    'Mail',
    username: 'alice',
    tags: ['work'],
    favorite: true,
  );
  final bank = entryItem('2', 'Bank', tags: ['money']);
  final blog = entryItem('3', 'Blog', username: 'bob', tags: ['work']);
  late EntriesCubit cubit;

  setUp(() => cubit = EntriesCubit(fakeSession(items: [mail, bank, blog])));
  tearDown(() => cubit.close());

  List<String> titles() => [for (final e in cubit.state.items) e.title];

  test('loading lists every entry and the tags in use', () async {
    await cubit.load();

    expect(titles(), ['Mail', 'Bank', 'Blog']);
    expect(cubit.state.tags, ['money', 'work']);
    expect(cubit.state.loaded, isTrue);
  });

  test('searching narrows the list but keeps every tag to choose', () async {
    await cubit.search('bo');

    expect(titles(), ['Blog']);
    expect(cubit.state.tags, ['money', 'work']);
  });

  test('a tag and the favourites filter combine', () async {
    await cubit.filterTag('work');
    expect(titles(), ['Mail', 'Blog']);

    await cubit.toggleFavorites();
    expect(titles(), ['Mail']);
  });

  test('clearing the tag shows everything again', () async {
    await cubit.filterTag('money');
    await cubit.filterTag(null);

    expect(titles(), ['Mail', 'Bank', 'Blog']);
  });

  test('a slow earlier search cannot overwrite a newer one', () async {
    final slow = Completer<List<dynamic>>();
    final session = fakeSession(items: [mail, bank, blog]);
    when(
      () => session.list(
        query: 'ma',
        tag: any(named: 'tag'),
        favoritesOnly: any(named: 'favoritesOnly'),
      ),
    ).thenAnswer((_) async => [mail, ...await slow.future]);
    final racing = EntriesCubit(session);
    addTearDown(racing.close);

    final first = racing.search('ma');
    await racing.search('bank');
    slow.complete([]);
    await first;

    expect([for (final e in racing.state.items) e.title], ['Bank']);
    expect(racing.state.query, 'bank');
  });
}
