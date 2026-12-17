import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../l10n/app_localizations.dart';
import '../../core/bridge/core_info.dart';
import '../../core/bridge/vault_gateway.dart';
import '../../core/settings/app_settings.dart';
import '../../core/settings/settings_cubit.dart';
import '../../rust/api/types.dart';
import '../../rust/api/vault.dart';
import '../session/session_cubit.dart';
import '../session/vault_repository.dart';

const _backgroundOptions = [
  Duration(seconds: 15),
  Duration(seconds: 30),
  Duration(minutes: 1),
  Duration(minutes: 2),
  Duration(minutes: 5),
];
const _idleOptions = [
  Duration(minutes: 1),
  Duration(minutes: 2),
  Duration(minutes: 5),
  Duration(minutes: 10),
  Duration(minutes: 15),
];
const _clipboardOptions = [
  Duration(seconds: 15),
  Duration(seconds: 30),
  Duration(seconds: 60),
  Duration(seconds: 120),
];
const _passwordOptions = [
  Duration(days: 7),
  Duration(days: 14),
  Duration(days: 30),
  Duration(days: 90),
];

String _label(AppLocalizations l10n, Duration d) {
  if (d.inDays > 0) return l10n.daysLabel(d.inDays);
  if (d.inMinutes > 0 && d.inSeconds % 60 == 0) {
    return l10n.minutesLabel(d.inMinutes);
  }
  return l10n.secondsLabel(d.inSeconds);
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.session,
    required this.settings,
    required this.gateway,
    required this.info,
  });

  final SessionCubit session;
  final SettingsCubit settings;
  final VaultGateway gateway;
  final CoreInfo info;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final Future<String> _version = widget.info.version();
  bool _busy = false;

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _changePassword() async {
    final l10n = AppLocalizations.of(context);
    final password = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(
        gateway: widget.gateway,
        check: widget.session.checkPassword,
      ),
    );
    if (password == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final problem = await widget.session.changePassword(password);
      if (mounted) {
        _say(problem == null ? l10n.passwordChanged : l10n.passwordNotUploaded);
      }
    } on CloudUnreachable {
      if (mounted) _say(l10n.needDrive);
    } on Exception {
      if (mounted) _say(l10n.errorUnknown);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _merge() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final changed = await widget.session.mergeAnother();
      if (!mounted || changed == null) return;
      _say(changed == 0 ? l10n.nothingNew : l10n.mergedChanges(changed));
    } on BridgeError {
      if (mounted) _say(l10n.notACopy);
    } on Exception {
      if (mounted) _say(l10n.errorUnknown);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _durationTile(
    AppLocalizations l10n,
    Key key,
    String title,
    Duration value,
    List<Duration> options,
    AppSettings Function(Duration) apply,
  ) {
    final choices = {...options, value}.toList()..sort();
    return ListTile(
      title: Text(title),
      trailing: DropdownButton<Duration>(
        key: key,
        value: value,
        items: [
          for (final d in choices)
            DropdownMenuItem(value: d, child: Text(_label(l10n, d))),
        ],
        onChanged: (d) {
          if (d != null) widget.settings.update(apply(d));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: AbsorbPointer(
        absorbing: _busy,
        child: BlocBuilder<SettingsCubit, AppSettings>(
          bloc: widget.settings,
          builder: (context, s) => ListView(
            children: [
              if (_busy) const LinearProgressIndicator(),
              _Section(l10n.sectionSecurity),
              _durationTile(
                l10n,
                const Key('background-limit'),
                l10n.lockAfterBackground,
                s.backgroundLimit,
                _backgroundOptions,
                (d) => s.copyWith(backgroundLimit: d),
              ),
              _durationTile(
                l10n,
                const Key('idle-limit'),
                l10n.lockAfterIdle,
                s.idleLimit,
                _idleOptions,
                (d) => s.copyWith(idleLimit: d),
              ),
              _durationTile(
                l10n,
                const Key('clipboard-clear'),
                l10n.clipboardClear,
                s.clipboardClear,
                _clipboardOptions,
                (d) => s.copyWith(clipboardClear: d),
              ),
              _durationTile(
                l10n,
                const Key('password-every'),
                l10n.passwordEvery,
                s.passwordEvery,
                _passwordOptions,
                (d) => s.copyWith(passwordEvery: d),
              ),
              ListTile(
                title: Text(l10n.language),
                trailing: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'vi', label: Text('Tiếng Việt')),
                    ButtonSegment(value: 'en', label: Text('English')),
                  ],
                  selected: {s.locale.languageCode},
                  onSelectionChanged: (code) => widget.settings.update(
                    s.copyWith(locale: Locale(code.single)),
                  ),
                ),
              ),
              _Section(l10n.sectionVault),
              ListTile(
                key: const Key('change-password'),
                leading: const Icon(Icons.password),
                title: Text(l10n.changePassword),
                onTap: _changePassword,
              ),
              ListTile(
                key: const Key('merge-copy'),
                leading: const Icon(Icons.merge),
                title: Text(l10n.mergeCopy),
                subtitle: Text(l10n.mergeCopyHint),
                onTap: _merge,
              ),
              ListTile(
                key: const Key('open-backups'),
                leading: const Icon(Icons.history),
                title: Text(l10n.backups),
                onTap: () => context.push('/home/settings/backups'),
              ),
              FutureBuilder<String>(
                future: _version,
                builder: (_, snapshot) => ListTile(
                  title: Text(
                    snapshot.hasData
                        ? l10n.homeCoreVersion(snapshot.data!)
                        : '',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(title, style: Theme.of(context).textTheme.titleSmall),
  );
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.gateway, required this.check});

  final VaultGateway gateway;
  final Future<bool> Function(String) check;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _repeat = TextEditingController();
  String? _problem;
  bool _checking = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _confirm(AppLocalizations l10n) async {
    final password = _new.text;
    if (password != _repeat.text) {
      setState(() => _problem = l10n.passwordsDiffer);
      return;
    }
    final strength = await widget.gateway.assessStrength(password);
    if (!mounted) return;
    if (strength.verdict == StrengthVerdict.tooWeak) {
      setState(() => _problem = l10n.passwordTooWeak);
      return;
    }
    setState(() {
      _problem = null;
      _checking = true;
    });
    final correct = await widget.check(_current.text);
    if (!mounted) return;
    if (!correct) {
      setState(() {
        _checking = false;
        _problem = l10n.currentPasswordWrong;
      });
      return;
    }
    Navigator.pop(context, password);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.changePassword),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_checking) const LinearProgressIndicator(),
          TextField(
            key: const Key('current-password'),
            controller: _current,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(labelText: l10n.currentPassword),
          ),
          TextField(
            key: const Key('new-password'),
            controller: _new,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(labelText: l10n.newPassword),
          ),
          TextField(
            key: const Key('repeat-password'),
            controller: _repeat,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(labelText: l10n.repeatPassword),
          ),
          if (_problem case final problem?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                problem,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          key: const Key('confirm-password'),
          onPressed: _checking ? null : () => _confirm(l10n),
          child: Text(l10n.changePassword),
        ),
      ],
    );
  }
}

class BackupsPage extends StatefulWidget {
  const BackupsPage({super.key, required this.session, required this.vault});

  final SessionCubit session;
  final VaultSession vault;

  @override
  State<BackupsPage> createState() => _BackupsPageState();
}

class _BackupsPageState extends State<BackupsPage> {
  late Future<List<BackupItem>> _backups = widget.vault.listBackups();

  Future<void> _restore(BackupItem backup) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.restoreTitle),
        content: Text(l10n.restoreBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.restore),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.session.restoreBackup(backup.path);
      messenger.showSnackBar(SnackBar(content: Text(l10n.restored)));
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.saveFailed)));
    }
    if (!mounted) return;
    final reloaded = widget.vault.listBackups();
    setState(() {
      _backups = reloaded;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final format = DateFormat('dd/MM/yyyy HH:mm');
    return Scaffold(
      appBar: AppBar(title: Text(l10n.backups)),
      body: FutureBuilder<List<BackupItem>>(
        future: _backups,
        builder: (context, snapshot) {
          final backups = snapshot.data;
          if (backups == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (backups.isEmpty) return Center(child: Text(l10n.noBackups));
          return ListView.builder(
            itemCount: backups.length,
            itemBuilder: (_, i) => ListTile(
              title: Text(
                format.format(
                  DateTime.fromMillisecondsSinceEpoch(backups[i].takenAt),
                ),
              ),
              subtitle: Text('${(backups[i].size.toInt() / 1024).ceil()} KB'),
              trailing: IconButton(
                key: Key('restore-$i'),
                icon: const Icon(Icons.restore),
                tooltip: l10n.restore,
                onPressed: () => _restore(backups[i]),
              ),
            ),
          );
        },
      ),
    );
  }
}
