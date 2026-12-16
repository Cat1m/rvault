import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../l10n/app_localizations.dart';
import '../../core/bridge/vault_gateway.dart';
import 'generator_cubit.dart';
import 'generator_state.dart';

class GeneratorSheet extends StatefulWidget {
  const GeneratorSheet({super.key, required this.gateway});

  final VaultGateway gateway;

  @override
  State<GeneratorSheet> createState() => _GeneratorSheetState();
}

class _GeneratorSheetState extends State<GeneratorSheet> {
  late final GeneratorCubit _cubit = GeneratorCubit(widget.gateway)..start();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<GeneratorCubit, GeneratorState>(
      bloc: _cubit,
      builder: (context, state) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.generatorTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              SegmentedButton<GeneratorMode>(
                segments: [
                  ButtonSegment(
                    value: GeneratorMode.password,
                    label: Text(l10n.modePassword),
                  ),
                  ButtonSegment(
                    value: GeneratorMode.passphrase,
                    label: Text(l10n.modePassphrase),
                  ),
                ],
                selected: {state.mode},
                onSelectionChanged: (mode) => _cubit.setMode(mode.single),
              ),
              const SizedBox(height: 12),
              SelectableText(
                state.value,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 18),
              ),
              Text(l10n.entropyLabel(state.entropyBits.toStringAsFixed(0))),
              if (state.mode == GeneratorMode.password) ...[
                Text(l10n.lengthLabel(state.length)),
                Slider(
                  value: state.length.toDouble(),
                  min: GeneratorCubit.minLength.toDouble(),
                  max: GeneratorCubit.maxLength.toDouble(),
                  divisions:
                      GeneratorCubit.maxLength - GeneratorCubit.minLength,
                  onChanged: (v) => _cubit.setLength(v.round()),
                ),
                SwitchListTile(
                  title: Text(l10n.symbols),
                  value: state.symbols,
                  onChanged: _cubit.setSymbols,
                ),
              ] else ...[
                Text(l10n.wordsLabel(state.words)),
                Slider(
                  value: state.words.toDouble(),
                  min: GeneratorCubit.minWords.toDouble(),
                  max: GeneratorCubit.maxWords.toDouble(),
                  divisions: GeneratorCubit.maxWords - GeneratorCubit.minWords,
                  onChanged: (v) => _cubit.setWords(v.round()),
                ),
              ],
              Row(
                children: [
                  TextButton(
                    key: const Key('regenerate'),
                    onPressed: _cubit.start,
                    child: Text(l10n.regenerate),
                  ),
                  const Spacer(),
                  FilledButton(
                    key: const Key('use-generated'),
                    onPressed: state.value.isEmpty
                        ? null
                        : () => Navigator.pop(context, state.value),
                    child: Text(l10n.useThis),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
