import 'package:freezed_annotation/freezed_annotation.dart';

part 'editor_state.freezed.dart';

enum EditorError { titleRequired, invalidTotp, invalidFieldName, saveFailed }

@freezed
sealed class EditorState with _$EditorState {
  const factory EditorState.idle() = EditorIdle;
  const factory EditorState.saving() = EditorSaving;
  const factory EditorState.saved() = EditorSaved;
  const factory EditorState.failed(EditorError error) = EditorFailed;
}
