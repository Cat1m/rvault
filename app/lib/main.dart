import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import 'src/app/rvault_app.dart';
import 'src/core/di/di.dart';
import 'src/core/settings/settings_cubit.dart';
import 'src/features/session/session_cubit.dart';
import 'src/rust/frb_generated.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  final di = GetIt.instance;
  setupDependencies(di);
  await di<SettingsCubit>().load();
  di<SessionCubit>().start();
  runApp(
    RvaultApp(
      router: di<GoRouter>(),
      session: di<SessionCubit>(),
      settings: di<SettingsCubit>(),
    ),
  );
}
