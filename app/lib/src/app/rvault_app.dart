import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../core/ui/app_theme.dart';

class RvaultApp extends StatelessWidget {
  const RvaultApp({
    super.key,
    required this.router,
    this.locale = const Locale('vi'),
  });

  final GoRouter router;
  final Locale locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'rvault',
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    );
  }
}
