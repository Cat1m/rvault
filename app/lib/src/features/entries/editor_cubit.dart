import 'package:flutter_bloc/flutter_bloc.dart';

import '../../rust/api/types.dart';
import '../../rust/api/vault.dart';
import 'editor_state.dart';
import 'entry_form.dart';

class EditorCubit extends Cubit<EditorState> {
  EditorCubit(this.vault, this.persist, {this.id})
    : super(const EditorState.idle());

  final VaultSession vault;
  final Future<void> Function() persist;
  String? id;
  bool _unsaved = false;
  bool _deleted = false;

  Future<EntryForm> prefill() async {
    final detail = await vault.detail(id: id!);
    final item = detail.item;
    return EntryForm(
      title: item.title,
      username: item.username ?? '',
      urls: item.urls.join('\n'),
      tags: item.tags.join(', '),
      notes: detail.hasNotes ? await vault.revealNotes(id: id!) : '',
      favorite: item.favorite,
      isSecureNote: item.isSecureNote,
      hasPassword: detail.hasPassword,
      hasTotp: detail.hasTotp,
      customFields: await vault.revealCustomFields(id: id!),
    );
  }

  Future<void> save(EntryForm form) async {
    final title = form.title.trim();
    if (title.isEmpty) {
      emit(const EditorState.failed(EditorError.titleRequired));
      return;
    }
    final fields = _fields(form.customFields);
    if (fields == null) {
      emit(const EditorState.failed(EditorError.invalidFieldName));
      return;
    }
    emit(const EditorState.saving());
    try {
      final current = id;
      if (current == null) {
        id = await vault.addEntry(
          entry: NewEntry(
            isSecureNote: form.isSecureNote,
            title: title,
            username: form.username,
            password: form.password,
            urls: _split(form.urls),
            tags: _split(form.tags),
            notes: form.notes,
            totpUri: form.totpUri,
            favorite: form.favorite,
            customFields: fields,
          ),
        );
        _unsaved = true;
      } else {
        final changed = await vault.updateEntry(
          id: current,
          edit: EntryEdit(
            title: title,
            username: form.username,
            urls: _split(form.urls),
            tags: _split(form.tags),
            favorite: form.favorite,
            password: _secret(form.password, clear: form.clearPassword),
            notes: form.notes,
            totpUri: _secret(form.totpUri, clear: form.clearTotp),
            customFields: fields,
          ),
        );
        _unsaved = _unsaved || changed;
      }
      if (_unsaved) await persist();
      _unsaved = false;
      emit(const EditorState.saved());
    } on BridgeError catch (e) {
      final totp = e.kind == ErrorKind.invalidInput && form.totpUri.isNotEmpty;
      emit(
        EditorState.failed(
          totp ? EditorError.invalidTotp : EditorError.saveFailed,
        ),
      );
    } on Exception {
      emit(const EditorState.failed(EditorError.saveFailed));
    }
  }

  Future<void> delete() async {
    emit(const EditorState.saving());
    try {
      if (!_deleted) {
        await vault.deleteEntry(id: id!);
        _deleted = true;
      }
      await persist();
      emit(const EditorState.saved());
    } on Exception {
      emit(const EditorState.failed(EditorError.saveFailed));
    }
  }

  String? _secret(String text, {required bool clear}) {
    if (clear) return '';
    return text.isEmpty ? null : text;
  }

  /// Null when a row has a value but no name, or two rows share a name (the core finds fields by name).
  List<CustomFieldInput>? _fields(List<CustomFieldInput> rows) {
    final fields = <CustomFieldInput>[];
    final seen = <String>{};
    for (final row in rows) {
      final name = row.name.trim();
      if (name.isEmpty && row.value.isEmpty) continue;
      if (name.isEmpty || !seen.add(name.toLowerCase())) return null;
      fields.add(
        CustomFieldInput(name: name, value: row.value, hidden: row.hidden),
      );
    }
    return fields;
  }

  List<String> _split(String text) => [
    for (final part in text.split(RegExp('[,\n]')))
      if (part.trim().isNotEmpty) part.trim(),
  ];
}
