import 'package:app/src/core/settings/app_settings.dart';
import 'package:app/src/core/settings/settings_cubit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  late FakeSettings store;
  late SettingsCubit cubit;

  setUp(() {
    store = FakeSettings();
    cubit = SettingsCubit(store);
  });
  tearDown(() => cubit.close());

  test('defaults are the ones in the design: 30 s, 5 min, 30 s, 14 days', () {
    expect(cubit.state.backgroundLimit, const Duration(seconds: 30));
    expect(cubit.state.idleLimit, const Duration(minutes: 5));
    expect(cubit.state.clipboardClear, const Duration(seconds: 30));
    expect(cubit.state.passwordEvery, const Duration(days: 14));
    expect(cubit.state.locale, const Locale('vi'));
  });

  test('a change is applied at once and written to the store', () async {
    await cubit.update(
      cubit.state.copyWith(idleLimit: const Duration(minutes: 10)),
    );

    expect(cubit.state.idleLimit, const Duration(minutes: 10));
    expect(store.stored.idleLimit, const Duration(minutes: 10));
  });

  test('settings saved earlier come back after a restart', () async {
    store.stored = const AppSettings(
      clipboardClear: Duration(seconds: 60),
      locale: Locale('en'),
    );

    await cubit.load();

    expect(cubit.state.clipboardClear, const Duration(seconds: 60));
    expect(cubit.state.locale, const Locale('en'));
  });
}
