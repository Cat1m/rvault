import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../core/bridge/core_info.dart';
import '../core/bridge/vault_gateway.dart';
import '../core/native/device.dart';
import '../core/native/url_opener.dart';
import '../core/settings/settings_cubit.dart';
import '../features/entries/detail_page.dart';
import '../features/entries/editor_page.dart';
import '../features/entries/entries_page.dart';
import '../features/session/onboarding_page.dart';
import '../features/settings/settings_page.dart';
import '../features/session/session_cubit.dart';
import '../features/session/session_state.dart';
import '../features/session/unlock_page.dart';

GoRouter createRouter(GetIt di) {
  final session = di<SessionCubit>();
  return GoRouter(
    refreshListenable: _StreamListenable(
      session.stream.map((state) => state.runtimeType).distinct(),
    ),
    redirect: (_, state) {
      final location = state.matchedLocation;
      return switch (session.state) {
        SessionLoading() => location == '/' ? null : '/',
        SessionNoVault() => location == '/onboarding' ? null : '/onboarding',
        SessionLocked() => location == '/unlock' ? null : '/unlock',
        SessionUnlocked() => location.startsWith('/home') ? null : '/home',
        SessionUnlocking() => null,
      };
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
        builder: (_, _) => switch (session.state) {
          SessionUnlocked(:final session) => EntriesPage(
            session: di<SessionCubit>(),
            vault: session,
          ),
          _ => const SizedBox.shrink(),
        },
        routes: [
          GoRoute(
            path: 'settings',
            builder: (_, _) => SettingsPage(
              session: di<SessionCubit>(),
              settings: di<SettingsCubit>(),
              gateway: di<VaultGateway>(),
              info: di<CoreInfo>(),
            ),
            routes: [
              GoRoute(
                path: 'backups',
                builder: (_, _) => switch (session.state) {
                  SessionUnlocked(:final session) => BackupsPage(
                    session: di<SessionCubit>(),
                    vault: session,
                  ),
                  _ => const SizedBox.shrink(),
                },
              ),
            ],
          ),
          GoRoute(
            path: 'entry/new',
            builder: (_, _) => switch (session.state) {
              SessionUnlocked(:final session) => EditorPage(
                session: di<SessionCubit>(),
                vault: session,
                gateway: di<VaultGateway>(),
              ),
              _ => const SizedBox.shrink(),
            },
          ),
          GoRoute(
            path: 'entry/:id',
            builder: (_, state) => switch (session.state) {
              SessionUnlocked(:final session) => DetailPage(
                session: di<SessionCubit>(),
                vault: session,
                id: state.pathParameters['id']!,
                clipboard: di<SecureClipboard>(),
                opener: di<UrlOpener>(),
                clearAfter: di<SettingsCubit>().state.clipboardClear,
              ),
              _ => const SizedBox.shrink(),
            },
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, state) => switch (session.state) {
                  SessionUnlocked(:final session) => EditorPage(
                    session: di<SessionCubit>(),
                    vault: session,
                    gateway: di<VaultGateway>(),
                    id: state.pathParameters['id'],
                  ),
                  _ => const SizedBox.shrink(),
                },
              ),
            ],
          ),
        ],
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
