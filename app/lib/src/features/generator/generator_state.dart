import 'package:freezed_annotation/freezed_annotation.dart';

part 'generator_state.freezed.dart';

enum GeneratorMode { password, passphrase }

@freezed
abstract class GeneratorState with _$GeneratorState {
  const factory GeneratorState({
    @Default(GeneratorMode.password) GeneratorMode mode,
    @Default(20) int length,
    @Default(true) bool symbols,
    @Default(5) int words,
    @Default('') String value,
    @Default(0.0) double entropyBits,
  }) = _GeneratorState;
}
