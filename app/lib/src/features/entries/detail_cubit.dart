import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/native/device.dart';
import '../../core/native/url_opener.dart';
import '../../rust/api/types.dart';
import '../../rust/api/vault.dart';
import 'detail_state.dart';

class DetailCubit extends Cubit<DetailState> {
  DetailCubit(
    this.session,
    this.id,
    this.clipboard,
    this.opener, {
    this.clearAfter = const Duration(seconds: 30),
  }) : super(const DetailState.loading());

  final VaultSession session;
  final String id;
  final SecureClipboard clipboard;
  final UrlOpener opener;
  final Duration clearAfter;
  Timer? _ticker;

  Future<void> load() async {
    _ticker?.cancel();
    final EntryDetail detail;
    try {
      detail = await session.detail(id: id);
    } on BridgeError {
      emit(const DetailState.missing());
      return;
    }
    emit(
      DetailState.loaded(detail: detail, fields: await _visibleFields(detail)),
    );
    if (!detail.hasTotp) return;
    await _refreshTotp();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _refreshTotp());
  }

  Future<void> togglePassword() => _toggle(
    (s) => s.password,
    () => session.revealPassword(id: id),
    (s, value) => s.copyWith(password: value),
  );

  Future<void> toggleNotes() => _toggle(
    (s) => s.notes,
    () => session.revealNotes(id: id),
    (s, value) => s.copyWith(notes: value),
  );

  Future<void> toggleField(String name) async {
    final current = _loaded;
    if (current == null) return;
    final shown = current.fields.containsKey(name);
    final value = shown ? null : await _fieldValue(name);
    if (_loaded case final now? when !isClosed) {
      final fields = {...now.fields};
      if (value == null) {
        fields.remove(name);
      } else {
        fields[name] = value;
      }
      emit(now.copyWith(fields: fields));
    }
  }

  Future<void> copyField(String name) async {
    final value = await _fieldValue(name);
    if (value != null) await _copy(value);
  }

  Future<void> toggleHistory() async {
    final current = _loaded;
    if (current == null) return;
    final history = current.history == null
        ? await session.passwordHistory(id: id)
        : null;
    if (_loaded case final now? when !isClosed) {
      emit(now.copyWith(history: history));
    }
  }

  Future<void> copyHistory(int index) async {
    final history = await session.passwordHistory(id: id);
    if (index < history.length) await _copy(history[index].password);
  }

  Future<void> copyUsername() async {
    final username = _loaded?.detail.item.username;
    if (username != null) await _copy(username);
  }

  Future<void> copyPassword() async =>
      _copy(await session.revealPassword(id: id));

  Future<void> copyTotp() async => _copy((await session.totpNow(id: id)).code);

  Future<bool> openUrl(String url) async {
    var uri = Uri.tryParse(url.trim());
    if (uri != null && !uri.hasScheme) uri = Uri.tryParse('https://$url');
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return false;
    }
    return opener.open(uri);
  }

  @override
  Future<void> close() {
    _ticker?.cancel();
    return super.close();
  }

  DetailLoaded? get _loaded => switch (state) {
    final DetailLoaded loaded => loaded,
    _ => null,
  };

  Future<String?> _fieldValue(String name) async {
    final fields = await session.revealCustomFields(id: id);
    for (final field in fields) {
      if (field.name == name) return field.value;
    }
    return null;
  }

  Future<Map<String, String>> _visibleFields(EntryDetail detail) async {
    if (detail.customFields.isEmpty) return const {};
    final fields = await session.revealCustomFields(id: id);
    return {
      for (final field in fields)
        if (!field.hidden) field.name: field.value,
    };
  }

  Future<void> _copy(String text) =>
      clipboard.copy(text, clearAfter: clearAfter);

  Future<void> _toggle(
    String? Function(DetailLoaded) read,
    Future<String> Function() reveal,
    DetailLoaded Function(DetailLoaded, String?) write,
  ) async {
    final current = _loaded;
    if (current == null) return;
    final value = read(current) == null ? await reveal() : null;
    if (_loaded case final now? when !isClosed) emit(write(now, value));
  }

  Future<void> _refreshTotp() async {
    try {
      final totp = await session.totpNow(id: id);
      if (_loaded case final now? when !isClosed) {
        emit(now.copyWith(totp: totp));
      }
    } on BridgeError {
      return;
    }
  }
}
