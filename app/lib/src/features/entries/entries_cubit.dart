import 'package:flutter_bloc/flutter_bloc.dart';

import '../../rust/api/vault.dart';
import 'entries_state.dart';

class EntriesCubit extends Cubit<EntriesState> {
  EntriesCubit(this.session) : super(const EntriesState());

  final VaultSession session;
  int _latest = 0;

  Future<void> load() => _apply(state);

  Future<void> search(String query) => _apply(state.copyWith(query: query));

  Future<void> filterTag(String? tag) => _apply(state.copyWith(tag: tag));

  Future<void> toggleFavorites() =>
      _apply(state.copyWith(favoritesOnly: !state.favoritesOnly));

  Future<void> _apply(EntriesState next) async {
    final ticket = ++_latest;
    emit(next);
    final (items, all) = await (
      session.list(
        query: next.query.isEmpty ? null : next.query,
        tag: next.tag,
        favoritesOnly: next.favoritesOnly,
      ),
      session.list(favoritesOnly: false),
    ).wait;
    if (ticket != _latest || isClosed) return;
    final tags = {for (final e in all) ...e.tags}.toList()..sort();
    emit(next.copyWith(items: items, tags: tags, loaded: true));
  }
}
