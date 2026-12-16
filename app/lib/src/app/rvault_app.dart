import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../core/settings/app_settings.dart';
import '../core/settings/settings_cubit.dart';
import '../core/ui/app_theme.dart';
import '../features/session/auto_lock.dart';
import '../features/session/session_cubit.dart';

class RvaultApp extends StatelessWidget {
  const RvaultApp({
    super.key,
    required this.router,
    required this.session,
    required this.settings,
  });

  final GoRouter router;
  final SessionCubit session;
  final SettingsCubit settings;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, AppSettings>(
      bloc: settings,
      buildWhen: (a, b) => a.locale != b.locale,
      builder: (_, state) => MaterialApp.router(
        title: 'rvault',
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        locale: state.locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (_, child) => AutoLock(session: session, child: child!),
      ),
    );
  }
}
