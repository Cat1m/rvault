import 'package:freezed_annotation/freezed_annotation.dart';

import '../../rust/api/types.dart';

part 'detail_state.freezed.dart';

@freezed
sealed class DetailState with _$DetailState {
  const factory DetailState.loading() = DetailLoading;
  const factory DetailState.missing() = DetailMissing;
  const factory DetailState.loaded({
    required EntryDetail detail,
    String? password,
    String? notes,
    TotpNow? totp,
    @Default({}) Map<String, String> fields,
    List<HistoryItem>? history,
  }) = DetailLoaded;
}
