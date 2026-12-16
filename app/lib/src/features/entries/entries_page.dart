import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../rust/api/types.dart';
import '../../rust/api/vault.dart';
import '../session/session_banners.dart';
import '../session/session_cubit.dart';
import '../session/session_state.dart';
import 'entries_cubit.dart';
import 'entries_state.dart';

class EntriesPage extends StatefulWidget {
  const EntriesPage({super.key, required this.session, required this.vault});

  final SessionCubit session;
  final VaultSession vault;

  @override
  State<EntriesPage> createState() => _EntriesPageState();
}

class _EntriesPageState extends State<EntriesPage> {
  late final EntriesCubit _entries = EntriesCubit(widget.vault)..load();

  Future<void> _open(String location) async {
    await context.push(location);
    await _entries.load();
  }

  @override
  void dispose() {
    _entries.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocListener<SessionCubit, SessionState>(
      bloc: widget.session,
      listenWhen: revisionChanged,
      listener: (_, _) => _entries.load(),
      child: BlocBuilder<EntriesCubit, EntriesState>(
        bloc: _entries,
        builder: (context, state) => Scaffold(
          appBar: AppBar(
            title: const Text('rvault'),
            actions: [
              IconButton(
                icon: Icon(
                  state.favoritesOnly ? Icons.star : Icons.star_border,
                ),
                tooltip: l10n.favoritesOnly,
                onPressed: _entries.toggleFavorites,
              ),
              IconButton(
                key: const Key('open-settings'),
                icon: const Icon(Icons.settings),
                tooltip: l10n.settings,
                onPressed: () => _open('/home/settings'),
              ),
              IconButton(
                icon: const Icon(Icons.lock),
                tooltip: l10n.lock,
                onPressed: widget.session.lock,
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            key: const Key('add-entry'),
            tooltip: l10n.addEntry,
            onPressed: () => _open('/home/entry/new'),
            child: const Icon(Icons.add),
          ),
          body: Column(
            children: [
              SessionBanners(session: widget.session),
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  key: const Key('search'),
                  decoration: InputDecoration(
                    hintText: l10n.searchHint,
                    prefixIcon: const Icon(Icons.search),
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: _entries.search,
                ),
              ),
              if (state.tags.isNotEmpty)
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      for (final tag in state.tags)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(tag),
                            selected: state.tag == tag,
                            onSelected: (on) =>
                                _entries.filterTag(on ? tag : null),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: _EntryList(state: state, onOpen: _open),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

bool revisionChanged(SessionState before, SessionState after) =>
    before is SessionUnlocked &&
    after is SessionUnlocked &&
    before.revision != after.revision;

class _EntryList extends StatelessWidget {
  const _EntryList({required this.state, required this.onOpen});

  final EntriesState state;
  final void Function(String location) onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!state.loaded) return const SizedBox.shrink();
    if (state.items.isEmpty) {
      final filtered =
          state.query.isNotEmpty || state.tag != null || state.favoritesOnly;
      return Center(child: Text(filtered ? l10n.noResults : l10n.emptyVault));
    }
    return ListView.builder(
      itemCount: state.items.length,
      itemBuilder: (context, i) {
        final EntryItem entry = state.items[i];
        return ListTile(
          leading: Icon(entry.isSecureNote ? Icons.notes : Icons.key),
          title: Text(entry.title),
          subtitle: entry.username == null ? null : Text(entry.username!),
          trailing: entry.favorite ? const Icon(Icons.star) : null,
          onTap: () => onOpen('/home/entry/${entry.id}'),
        );
      },
    );
  }
}
