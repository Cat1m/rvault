import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../core/bridge/core_info.dart';
import '../core/bridge/vault_gateway.dart';
import '../features/home/home_page.dart';
import '../features/session/onboarding_page.dart';
import '../features/session/session_cubit.dart';
import '../features/session/session_state.dart';
import '../features/session/unlock_page.dart';

GoRouter createRouter(GetIt di) {
  final session = di<SessionCubit>();
  return GoRouter(
    refreshListenable: _StreamListenable(session.stream),
    redirect: (_, state) {
      final target = switch (session.state) {
        SessionLoading() => '/',
        SessionNoVault() => '/onboarding',
        SessionLocked() => '/unlock',
        SessionUnlocked() => '/home',
        SessionUnlocking() => null,
      };
      return target == state.matchedLocation ? null : target;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (_, _) =>
            OnboardingPage(session: session, gateway: di<VaultGateway>()),
      ),
      GoRoute(
        path: '/unlock',
        builder: (_, _) => UnlockPage(session: session),
      ),
      GoRoute(
        path: '/home',
        builder: (_, _) => HomePage(info: di<CoreInfo>(), session: session),
      ),
    ],
  );
}

class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<Object?> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
