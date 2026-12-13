import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../bridge/core_info.dart';

void setupDependencies(GetIt di) {
  di.registerLazySingleton<CoreInfo>(BridgeCoreInfo.new);
  di.registerLazySingleton<GoRouter>(() => createRouter(di));
}
