import 'package:app/src/app/rvault_app.dart';
import 'package:app/src/core/bridge/core_info.dart';
import 'package:app/src/core/di/di.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

class FakeCoreInfo implements CoreInfo {
  @override
  Future<String> version() async => '9.9.9';
}

void main() {
  Future<void> pumpApp(WidgetTester tester, {Locale? locale}) async {
    final di = GetIt.asNewInstance();
    setupDependencies(di);
    di.allowReassignment = true;
    di.registerSingleton<CoreInfo>(FakeCoreInfo());

    final router = di<GoRouter>();
    await tester.pumpWidget(
      locale == null
          ? RvaultApp(router: router)
          : RvaultApp(router: router, locale: locale),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows Vietnamese even on a phone set to English', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await pumpApp(tester);

    expect(find.text('rvault'), findsOneWidget);
    expect(find.text('Lõi 9.9.9'), findsOneWidget);
  });

  testWidgets('shows English when the app locale is English', (tester) async {
    await pumpApp(tester, locale: const Locale('en'));

    expect(find.text('Core 9.9.9'), findsOneWidget);
  });
}
