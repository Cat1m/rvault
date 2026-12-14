import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../l10n/app_localizations.dart';
import '../../core/bridge/core_info.dart';
import '../session/session_cubit.dart';
import '../session/session_messages.dart';
import '../session/session_state.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.info, required this.session});

  final CoreInfo info;
  final SessionCubit session;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final Future<String> _version = widget.info.version();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('rvault'),
        actions: [
          IconButton(
            icon: const Icon(Icons.lock),
            tooltip: l10n.lock,
            onPressed: widget.session.lock,
          ),
        ],
      ),
      body: BlocBuilder<SessionCubit, SessionState>(
        bloc: widget.session,
        builder: (context, state) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (state case SessionUnlocked(:final problem?))
              Card(
                child: ListTile(
                  leading: const Icon(Icons.cloud_off),
                  title: Text(l10n.cloudProblem(problem)),
                ),
              ),
            if (state case SessionUnlocked(offerBiometrics: true))
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.fingerprint),
                      title: Text(l10n.offerBiometrics),
                    ),
                    OverflowBar(
                      children: [
                        TextButton(
                          onPressed: widget.session.dismissBiometrics,
                          child: Text(l10n.notNow),
                        ),
                        TextButton(
                          onPressed: () => widget.session.enableBiometrics(
                            title: l10n.enrollPrompt,
                            cancel: l10n.cancel,
                          ),
                          child: Text(l10n.enable),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            Center(child: Text(l10n.unlocked)),
            Center(
              child: FutureBuilder<String>(
                future: _version,
                builder: (_, snapshot) => switch (snapshot) {
                  AsyncSnapshot(:final data?) => Text(
                    l10n.homeCoreVersion(data),
                  ),
                  AsyncSnapshot(:final error?) => Text(
                    l10n.homeCoreUnavailable('$error'),
                  ),
                  _ => const CircularProgressIndicator(),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
