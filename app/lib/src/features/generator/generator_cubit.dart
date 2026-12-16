import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/bridge/vault_gateway.dart';
import 'generator_state.dart';

class GeneratorCubit extends Cubit<GeneratorState> {
  GeneratorCubit(this.gateway) : super(const GeneratorState());

  static const minLength = 8;
  static const maxLength = 64;
  static const minWords = 3;
  static const maxWords = 10;

  final VaultGateway gateway;
  int _latest = 0;

  Future<void> start() => _generate(state);

  Future<void> setMode(GeneratorMode mode) =>
      _generate(state.copyWith(mode: mode));

  Future<void> setLength(int length) => _generate(
    state.copyWith(length: length.clamp(minLength, maxLength).toInt()),
  );

  Future<void> setSymbols(bool symbols) =>
      _generate(state.copyWith(symbols: symbols));

  Future<void> setWords(int words) =>
      _generate(state.copyWith(words: words.clamp(minWords, maxWords).toInt()));

  Future<void> _generate(GeneratorState next) async {
    final ticket = ++_latest;
    emit(next);
    final generated = switch (next.mode) {
      GeneratorMode.password => await gateway.generatePassword(
        next.length,
        next.symbols,
      ),
      GeneratorMode.passphrase => await gateway.generatePassphrase(next.words),
    };
    if (ticket != _latest || isClosed) return;
    emit(
      next.copyWith(value: generated.value, entropyBits: generated.entropyBits),
    );
  }
}
