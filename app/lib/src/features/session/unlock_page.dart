import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../l10n/app_localizations.dart';
import 'session_cubit.dart';
import 'session_form.dart';
import 'session_messages.dart';
import 'session_state.dart';

class UnlockPage extends StatefulWidget {
  const UnlockPage({super.key, required this.session});

  final SessionCubit session;

  @override
  State<UnlockPage> createState() => _UnlockPageState();
}

class _UnlockPageState extends State<UnlockPage> {
  final _password = TextEditingController();
  String _vaultName = '';
  bool _biometrics = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _unlock() {
    final password = _password.text;
    if (password.isEmpty) return;
    _password.clear();
    widget.session.unlock(password);
  }

  Future<void> _confirmForget(AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.otherVaultTitle),
        content: Text(l10n.otherVaultBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.remove),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await widget.session.forget();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<SessionCubit, SessionState>(
      bloc: widget.session,
      builder: (context, state) {
        if (state is SessionLocked) {
          _vaultName = state.vaultName;
          _biometrics = state.biometrics;
        }
        return SessionForm(
          busy: state is SessionUnlocking,
          children: [
            Text(_vaultName, style: Theme.of(context).textTheme.titleMedium),
            PasswordField(
              controller: _password,
              label: l10n.masterPassword,
              onSubmitted: _unlock,
            ),
            if (state case SessionLocked(:final error?))
              ErrorText(l10n.sessionError(error)),
            FilledButton(onPressed: _unlock, child: Text(l10n.unlock)),
            if (_biometrics)
              OutlinedButton.icon(
                icon: const Icon(Icons.fingerprint),
                label: Text(l10n.useBiometrics),
                onPressed: () => widget.session.unlockWithBiometrics(
                  title: l10n.unlockPrompt,
                  cancel: l10n.cancel,
                ),
              ),
            TextButton(
              onPressed: () => _confirmForget(l10n),
              child: Text(l10n.otherVault),
            ),
          ],
        );
      },
    );
  }
}
