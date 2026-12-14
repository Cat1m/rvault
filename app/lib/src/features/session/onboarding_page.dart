import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../l10n/app_localizations.dart';
import '../../core/bridge/vault_gateway.dart';
import '../../rust/api/types.dart';
import 'session_cubit.dart';
import 'session_form.dart';
import 'session_messages.dart';
import 'session_state.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    required this.session,
    required this.gateway,
  });

  final SessionCubit session;
  final VaultGateway gateway;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _creating = false;
  String? _problem;

  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _create(AppLocalizations l10n) async {
    final password = _password.text;
    if (password != _repeat.text) {
      setState(() => _problem = l10n.passwordsDiffer);
      return;
    }
    final strength = await widget.gateway.assessStrength(password);
    if (!mounted) return;
    if (strength.verdict == StrengthVerdict.tooWeak) {
      setState(() => _problem = l10n.passwordTooWeak);
      return;
    }
    if (strength.verdict == StrengthVerdict.weak && !await _useAnyway(l10n)) {
      return;
    }
    setState(() => _problem = null);
    await widget.session.create(password);
  }

  Future<bool> _useAnyway(AppLocalizations l10n) async {
    final use = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.weakTitle),
        content: Text(l10n.weakBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.useAnyway),
          ),
        ],
      ),
    );
    return use ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<SessionCubit, SessionState>(
      bloc: widget.session,
      builder: (context, state) => SessionForm(
        busy: state is SessionUnlocking,
        children: [
          if (state case SessionNoVault(:final error?))
            ErrorText(l10n.sessionError(error)),
          if (_creating) ...[
            Text(l10n.noRecovery),
            PasswordField(controller: _password, label: l10n.masterPassword),
            PasswordField(controller: _repeat, label: l10n.repeatPassword),
            if (_problem case final problem?) ErrorText(problem),
            FilledButton(
              onPressed: () => _create(l10n),
              child: Text(l10n.create),
            ),
            TextButton(
              onPressed: () => setState(() => _creating = false),
              child: Text(l10n.cancel),
            ),
          ] else ...[
            FilledButton(
              onPressed: () => setState(() => _creating = true),
              child: Text(l10n.createVault),
            ),
            OutlinedButton(
              onPressed: widget.session.pickExisting,
              child: Text(l10n.pickVault),
            ),
          ],
        ],
      ),
    );
  }
}
