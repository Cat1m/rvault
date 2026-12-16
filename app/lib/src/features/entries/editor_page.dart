import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../core/bridge/vault_gateway.dart';
import '../../rust/api/vault.dart';
import '../generator/generator_sheet.dart';
import '../generator/strength_meter.dart';
import '../session/session_cubit.dart';
import 'editor_cubit.dart';
import 'editor_state.dart';
import 'entry_form.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({
    super.key,
    required this.session,
    required this.vault,
    required this.gateway,
    this.id,
  });

  final SessionCubit session;
  final VaultSession vault;
  final VaultGateway gateway;
  final String? id;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late final EditorCubit _cubit = EditorCubit(
    widget.vault,
    widget.session.persist,
    id: widget.id,
  );
  final _title = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _urls = TextEditingController();
  final _tags = TextEditingController();
  final _notes = TextEditingController();
  final _totp = TextEditingController();
  bool _favorite = false;
  bool _secureNote = false;
  bool _showPassword = false;
  bool _ready = true;

  List<TextEditingController> get _controllers => [
    _title,
    _username,
    _password,
    _urls,
    _tags,
    _notes,
    _totp,
  ];

  @override
  void initState() {
    super.initState();
    for (final c in _controllers) {
      c.addListener(widget.session.touch);
    }
    _password.addListener(() => setState(() {}));
    if (widget.id != null) {
      _ready = false;
      _cubit.prefill().then(_fill);
    }
  }

  void _fill(EntryForm form) {
    if (!mounted) return;
    setState(() {
      _title.text = form.title;
      _username.text = form.username;
      _urls.text = form.urls;
      _tags.text = form.tags;
      _notes.text = form.notes;
      _favorite = form.favorite;
      _secureNote = form.isSecureNote;
      _ready = true;
    });
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    _cubit.close();
    super.dispose();
  }

  Future<void> _generate() async {
    final value = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => GeneratorSheet(gateway: widget.gateway),
    );
    if (value != null) _password.text = value;
  }

  void _save() => _cubit.save(
    EntryForm(
      title: _title.text,
      username: _username.text,
      password: _password.text,
      urls: _urls.text,
      tags: _tags.text,
      notes: _notes.text,
      totpUri: _totp.text,
      favorite: _favorite,
      isSecureNote: _secureNote,
    ),
  );

  String _message(AppLocalizations l10n, EditorError error) => switch (error) {
    EditorError.titleRequired => l10n.titleRequired,
    EditorError.invalidTotp => l10n.invalidTotp,
    EditorError.saveFailed => l10n.saveFailed,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final editing = widget.id != null;
    return BlocConsumer<EditorCubit, EditorState>(
      bloc: _cubit,
      listener: (context, state) {
        if (state is EditorSaved) context.pop();
      },
      builder: (context, state) => Scaffold(
        appBar: AppBar(
          title: Text(editing ? l10n.editEntry : l10n.addEntry),
          actions: [
            TextButton(
              key: const Key('save-entry'),
              onPressed: _ready && state is! EditorSaving ? _save : null,
              child: Text(l10n.save),
            ),
          ],
        ),
        body: !_ready
            ? const Center(child: CircularProgressIndicator())
            : AbsorbPointer(
                absorbing: state is EditorSaving,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (state is EditorSaving) const LinearProgressIndicator(),
                    if (state case EditorFailed(:final error))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          _message(l10n, error),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    _field(const Key('field-title'), _title, l10n.fieldTitle),
                    _field(
                      const Key('field-username'),
                      _username,
                      l10n.username,
                    ),
                    _field(
                      const Key('field-password'),
                      _password,
                      l10n.password,
                      obscure: !_showPassword,
                      helper: editing ? l10n.keepIfEmpty : null,
                      suffix: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              _showPassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            tooltip: _showPassword ? l10n.hide : l10n.show,
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                          ),
                          IconButton(
                            key: const Key('generate-password'),
                            icon: const Icon(Icons.casino),
                            tooltip: l10n.generatePassword,
                            onPressed: _generate,
                          ),
                        ],
                      ),
                    ),
                    if (_password.text.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: StrengthMeter(
                          gateway: widget.gateway,
                          password: _password.text,
                        ),
                      ),
                    _field(
                      const Key('field-urls'),
                      _urls,
                      l10n.urlsLabel,
                      lines: 3,
                    ),
                    _field(const Key('field-tags'), _tags, l10n.tagsLabel),
                    _field(
                      const Key('field-notes'),
                      _notes,
                      l10n.notes,
                      lines: 4,
                    ),
                    _field(
                      const Key('field-totp'),
                      _totp,
                      l10n.totpLink,
                      helper: editing ? l10n.keepIfEmpty : null,
                    ),
                    SwitchListTile(
                      title: Text(l10n.favorite),
                      value: _favorite,
                      onChanged: (v) => setState(() => _favorite = v),
                    ),
                    if (!editing)
                      SwitchListTile(
                        title: Text(l10n.secureNote),
                        value: _secureNote,
                        onChanged: (v) => setState(() => _secureNote = v),
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _field(
    Key key,
    TextEditingController controller,
    String label, {
    bool obscure = false,
    int lines = 1,
    String? helper,
    Widget? suffix,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: key,
      controller: controller,
      obscureText: obscure,
      autocorrect: !obscure && lines == 1 ? false : true,
      enableSuggestions: !obscure,
      minLines: lines,
      maxLines: obscure ? 1 : lines,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        suffixIcon: suffix,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}
