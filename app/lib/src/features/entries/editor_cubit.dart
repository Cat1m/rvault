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
    );
  }

  Future<void> save(EntryForm form) async {
    final title = form.title.trim();
    if (title.isEmpty) {
      emit(const EditorState.failed(EditorError.titleRequired));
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
            password: form.password.isEmpty ? null : form.password,
            notes: form.notes,
            totpUri: form.totpUri.isEmpty ? null : form.totpUri,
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

  List<String> _split(String text) => [
    for (final part in text.split(RegExp('[,\n]')))
      if (part.trim().isNotEmpty) part.trim(),
  ];
}
