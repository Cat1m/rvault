import 'package:app/src/features/generator/generator_cubit.dart';
import 'package:app/src/features/generator/generator_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  late FakeGateway gateway;
  late GeneratorCubit cubit;

  setUp(() {
    gateway = FakeGateway();
    cubit = GeneratorCubit(gateway);
  });
  tearDown(() => cubit.close());

  test('starts with a 20 character password', () async {
    await cubit.start();

    expect(cubit.state.value, 'x' * 20);
    expect(cubit.state.entropyBits, 100);
  });

  test('changing the length generates a new password of that length', () async {
    await cubit.setLength(32);

    expect(cubit.state.value, 'x' * 32);
  });

  test('the length stays between 8 and 64', () async {
    await cubit.setLength(3);
    expect(gateway.lastLength, 8);

    await cubit.setLength(500);
    expect(gateway.lastLength, 64);
  });

  test('turning symbols off is passed to the generator', () async {
    await cubit.setSymbols(false);

    expect(gateway.lastSymbols, isFalse);
  });

  test('switching to a passphrase generates words', () async {
    await cubit.setMode(GeneratorMode.passphrase);

    expect(cubit.state.value, 'word-word-word-word-word');
  });

  test('the word count stays between 3 and 10', () async {
    await cubit.setMode(GeneratorMode.passphrase);

    await cubit.setWords(1);
    expect(gateway.lastWords, 3);

    await cubit.setWords(99);
    expect(gateway.lastWords, 10);
  });
}
