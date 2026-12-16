import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../l10n/app_localizations.dart';
import 'session_cubit.dart';
import 'session_messages.dart';
import 'session_state.dart';
import 'vault_repository.dart';

class SessionBanners extends StatelessWidget {
  const SessionBanners({super.key, required this.session});

  final SessionCubit session;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<SessionCubit, SessionState>(
      bloc: session,
      builder: (context, state) => Column(
        children: [
          if (state case SessionUnlocked(:final problem?))
            Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_off),
                title: Text(l10n.cloudProblem(problem)),
                trailing: problem == CloudProblem.permissionLost
                    ? TextButton(
                        key: const Key('relink'),
                        onPressed: session.relink,
                        child: Text(l10n.relinkFile),
                      )
                    : null,
              ),
            ),
          if (state case SessionUnlocked(:final merged) when merged > 0)
            Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_download),
                title: Text(l10n.mergedFromDrive(merged)),
                trailing: IconButton(
                  key: const Key('dismiss-merged'),
                  icon: const Icon(Icons.close),
                  tooltip: l10n.dismiss,
                  onPressed: session.dismissMerged,
                ),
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
                        onPressed: session.dismissBiometrics,
                        child: Text(l10n.notNow),
                      ),
                      TextButton(
                        onPressed: () => session.enableBiometrics(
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
        ],
      ),
    );
  }
}
