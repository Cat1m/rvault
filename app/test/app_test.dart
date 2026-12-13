import 'package:app/src/app/rvault_app.dart';
import 'package:app/src/core/bridge/core_info.dart';
import 'package:app/src/core/di/di.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

class FakeCoreInfo implements CoreInfo {
  @override
  Future<String> version() async => '9.9.9';
}

void main() {
  testWidgets('the start page shows the version reported by the core', (
    tester,
  ) async {
    final di = GetIt.asNewInstance();
    setupDependencies(di);
    di.allowReassignment = true;
    di.registerSingleton<CoreInfo>(FakeCoreInfo());

    await tester.pumpWidget(RvaultApp(router: di<GoRouter>()));
    await tester.pumpAndSettle();

    expect(find.text('rvault'), findsOneWidget);
    expect(find.text('core 9.9.9'), findsOneWidget);
  });
}
