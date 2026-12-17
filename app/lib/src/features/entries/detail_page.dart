import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../core/native/device.dart';
import '../../core/native/url_opener.dart';
import '../../rust/api/types.dart';
import '../../rust/api/vault.dart';
import 'detail_cubit.dart';
import '../session/session_cubit.dart';
import '../session/session_state.dart';
import 'entries_page.dart' show revisionChanged;
import 'detail_state.dart';
import 'editor_cubit.dart';
import 'editor_state.dart';

class DetailPage extends StatefulWidget {
  const DetailPage({
    super.key,
    required this.session,
    required this.vault,
    required this.id,
    required this.clipboard,
    required this.opener,
    required this.clearAfter,
  });

  final SessionCubit session;
  final VaultSession vault;
  final String id;
  final SecureClipboard clipboard;
  final UrlOpener opener;
  final Duration clearAfter;

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  late final DetailCubit _cubit = DetailCubit(
    widget.vault,
    widget.id,
    widget.clipboard,
    widget.opener,
    clearAfter: widget.clearAfter,
  )..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _copy(Future<void> Function() copy) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await copy();
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.copiedAutoClear(_cubit.clearAfter.inSeconds)),
      ),
    );
  }

  Future<void> _edit() async {
    await context.push('/home/entry/${widget.id}/edit');
    await _cubit.load();
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.deleteTitle),
        content: Text(l10n.deleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final editor = EditorCubit(
      widget.vault,
      widget.session.persist,
      id: widget.id,
    );
    await editor.delete();
    final saved = editor.state is EditorSaved;
    await editor.close();
    if (saved) {
      router.pop();
    } else {
      messenger.showSnackBar(SnackBar(content: Text(l10n.saveFailed)));
    }
  }

  Future<void> _open(String url) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!await _cubit.openUrl(url)) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.cannotOpenUrl)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocListener<SessionCubit, SessionState>(
      bloc: widget.session,
      listenWhen: revisionChanged,
      listener: (_, _) => _cubit.load(),
      child: BlocBuilder<DetailCubit, DetailState>(
        bloc: _cubit,
        builder: (context, state) => switch (state) {
          DetailLoading() => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
          DetailMissing() => Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(l10n.entryMissing)),
          ),
          DetailLoaded() => _loaded(context, l10n, state),
        },
      ),
    );
  }

  Widget _loaded(BuildContext context, AppLocalizations l10n, DetailLoaded s) {
    final item = s.detail.item;
    return Scaffold(
      appBar: AppBar(
        title: Text(item.title),
        actions: [
          IconButton(
            key: const Key('edit-entry'),
            icon: const Icon(Icons.edit),
            tooltip: l10n.edit,
            onPressed: _edit,
          ),
          IconButton(
            key: const Key('delete-entry'),
            icon: const Icon(Icons.delete),
            tooltip: l10n.delete,
            onPressed: _delete,
          ),
        ],
      ),
      body: ListView(
        children: [
          if (item.username != null)
            _Field(
              label: l10n.username,
              value: item.username!,
              copyKey: const Key('copy-username'),
              copyTooltip: l10n.copy,
              onCopy: () => _copy(_cubit.copyUsername),
            ),
          if (s.detail.hasPassword)
            _Field(
              label: l10n.password,
              value: s.password ?? '••••••••',
              toggleKey: const Key('toggle-password'),
              revealed: s.password != null,
              showTooltip: l10n.show,
              hideTooltip: l10n.hide,
              onToggle: _cubit.togglePassword,
              copyKey: const Key('copy-password'),
              copyTooltip: l10n.copy,
              onCopy: () => _copy(_cubit.copyPassword),
            ),
          if (s.detail.historyCount > 0) ..._history(context, l10n, s),
          if (s.totp case final totp?) _totp(l10n, totp),
          for (final (i, url) in item.urls.indexed)
            _Field(
              label: i == 0 ? l10n.websites : '',
              value: url,
              copyKey: Key('open-url-$i'),
              copyIcon: Icons.open_in_new,
              copyTooltip: l10n.openLink,
              onCopy: () => _open(url),
            ),
          for (final (i, field) in s.detail.customFields.indexed)
            _Field(
              label: field.name,
              value: s.fields[field.name] ?? (field.hidden ? '••••••••' : ''),
              toggleKey: field.hidden ? Key('toggle-field-$i') : null,
              revealed: s.fields.containsKey(field.name),
              showTooltip: l10n.show,
              hideTooltip: l10n.hide,
              onToggle: field.hidden
                  ? () => _cubit.toggleField(field.name)
                  : null,
              copyKey: Key('copy-field-$i'),
              copyTooltip: l10n.copy,
              onCopy: () => _copy(() => _cubit.copyField(field.name)),
            ),
          if (s.detail.hasNotes)
            _Field(
              label: l10n.notes,
              value: s.notes ?? '••••••••',
              toggleKey: const Key('toggle-notes'),
              revealed: s.notes != null,
              showTooltip: l10n.show,
              hideTooltip: l10n.hide,
              onToggle: _cubit.toggleNotes,
            ),
          if (item.tags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 8,
                children: [for (final t in item.tags) Chip(label: Text(t))],
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _history(
    BuildContext context,
    AppLocalizations l10n,
    DetailLoaded s,
  ) {
    final dates = MaterialLocalizations.of(context);
    return [
      ListTile(
        key: const Key('toggle-history'),
        title: Text(l10n.passwordHistory(s.detail.historyCount)),
        trailing: Icon(
          s.history == null ? Icons.expand_more : Icons.expand_less,
        ),
        onTap: _cubit.toggleHistory,
      ),
      if (s.history case final history?)
        for (final (i, item) in history.indexed)
          _Field(
            label: dates.formatShortDate(
              DateTime.fromMillisecondsSinceEpoch(item.replacedAt),
            ),
            value: item.password,
            copyKey: Key('copy-history-$i'),
            copyTooltip: l10n.copy,
            onCopy: () => _copy(() => _cubit.copyHistory(i)),
          ),
    ];
  }

  Widget _totp(AppLocalizations l10n, TotpNow totp) => ListTile(
    title: Text(l10n.totpCode),
    subtitle: Text(totp.code, style: const TextStyle(fontSize: 24)),
    leading: SizedBox(
      width: 36,
      height: 36,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(value: totp.secondsLeft / totp.period),
          Text('${totp.secondsLeft}'),
        ],
      ),
    ),
    trailing: IconButton(
      key: const Key('copy-totp'),
      icon: const Icon(Icons.copy),
      tooltip: l10n.copy,
      onPressed: () => _copy(_cubit.copyTotp),
    ),
  );
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.value,
    this.copyKey,
    this.copyIcon = Icons.copy,
    this.copyTooltip,
    this.onCopy,
    this.toggleKey,
    this.revealed = false,
    this.showTooltip,
    this.hideTooltip,
    this.onToggle,
  });

  final String label;
  final String value;
  final Key? copyKey;
  final IconData copyIcon;
  final String? copyTooltip;
  final VoidCallback? onCopy;
  final Key? toggleKey;
  final bool revealed;
  final String? showTooltip;
  final String? hideTooltip;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) => ListTile(
    title: label.isEmpty ? null : Text(label),
    subtitle: Text(value),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onToggle != null)
          IconButton(
            key: toggleKey,
            icon: Icon(revealed ? Icons.visibility_off : Icons.visibility),
            tooltip: revealed ? hideTooltip : showTooltip,
            onPressed: onToggle,
          ),
        if (onCopy != null)
          IconButton(
            key: copyKey,
            icon: Icon(copyIcon),
            tooltip: copyTooltip,
            onPressed: onCopy,
          ),
      ],
    ),
  );
}
