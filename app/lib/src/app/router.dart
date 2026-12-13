import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../core/bridge/core_info.dart';
import '../features/home/home_page.dart';

GoRouter createRouter(GetIt di) => GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (_, _) => HomePage(info: di<CoreInfo>()),
    ),
  ],
);
