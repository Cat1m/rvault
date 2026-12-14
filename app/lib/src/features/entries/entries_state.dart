import 'package:freezed_annotation/freezed_annotation.dart';

import '../../rust/api/types.dart';

part 'entries_state.freezed.dart';

@freezed
abstract class EntriesState with _$EntriesState {
  const factory EntriesState({
    @Default([]) List<EntryItem> items,
    @Default([]) List<String> tags,
    @Default('') String query,
    String? tag,
    @Default(false) bool favoritesOnly,
    @Default(false) bool loaded,
  }) = _EntriesState;
}
