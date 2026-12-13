import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/ui/app_theme.dart';

class RvaultApp extends StatelessWidget {
  const RvaultApp({super.key, required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'rvault',
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      routerConfig: router,
    );
  }
}
