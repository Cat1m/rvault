import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../core/bridge/vault_gateway.dart';
import '../../rust/api/types.dart';

class StrengthMeter extends StatefulWidget {
  const StrengthMeter({
    super.key,
    required this.gateway,
    required this.password,
  });

  final VaultGateway gateway;
  final String password;

  @override
  State<StrengthMeter> createState() => _StrengthMeterState();
}

class _StrengthMeterState extends State<StrengthMeter> {
  late Future<Strength> _strength = widget.gateway.assessStrength(
    widget.password,
  );

  @override
  void didUpdateWidget(StrengthMeter old) {
    super.didUpdateWidget(old);
    if (old.password != widget.password) {
      _strength = widget.gateway.assessStrength(widget.password);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<Strength>(
      future: _strength,
      builder: (context, snapshot) {
        final strength = snapshot.data;
        if (strength == null) return const SizedBox(height: 20);
        final (label, color) = switch (strength.verdict) {
          StrengthVerdict.tooWeak => (l10n.strengthTooWeak, Colors.red),
          StrengthVerdict.weak => (l10n.strengthWeak, Colors.orange),
          StrengthVerdict.strong => (l10n.strengthStrong, Colors.green),
        };
        return Row(
          children: [
            Expanded(
              child: LinearProgressIndicator(
                value: (strength.score + 1) / 5,
                color: color,
              ),
            ),
            const SizedBox(width: 12),
            Text(label),
          ],
        );
      },
    );
  }
}
