import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/app_lock.dart';
import '../state/access_controls.dart';
import 'action_label.dart';
import 'analysis_blocks.dart';
import 'theme.dart';
import 'expandable_text.dart';

/// Accès à l'appli : code à quatre chiffres au moins, et lecture seule.
class AboutAccessSection extends StatefulWidget {
  const AboutAccessSection({super.key, required this.access});

  final AccessControls access;

  @override
  State<AboutAccessSection> createState() => _AboutAccessSectionState();
}

class _AboutAccessSectionState extends State<AboutAccessSection> {
  final _pin = TextEditingController();
  String? _message;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  /// Sortir de la lecture seule demande le code quand il est défini : c'est le mode invité.
  Future<void> _readOnly({required bool pOn}) async {
    if (pOn) {
      await widget.access.readOnly.set(pOn: true);

      return;
    }
    final vTexts = AppLocalizations.of(context);
    final vResult = await widget.access.lock.verify(_pin.text);
    _pin.clear();
    if (vResult == UnlockResult.ok) {
      await widget.access.readOnly.set(pOn: false);
    }
    if (mounted) {
      setState(
        () => _message = switch (vResult) {
          UnlockResult.ok => null,
          UnlockResult.wrong => vTexts.accessReadOnlyNeedsPin,
          UnlockResult.waiting => vTexts.lockWaiting(
            (widget.access.lock.waitLeft.inMilliseconds / 1000).ceil(),
          ),
        },
      );
    }
  }

  Future<void> _set() async {
    final vTexts = AppLocalizations.of(context);
    final vOk = await widget.access.lock.setPin(_pin.text);
    _pin.clear();
    if (mounted) {
      setState(() => _message = vOk ? vTexts.accessPinSaved : vTexts.accessPinInvalid);
    }
  }

  Future<void> _remove() async {
    final vTexts = AppLocalizations.of(context);
    final vResult = await widget.access.lock.removePin(_pin.text);
    _pin.clear();
    if (mounted) {
      setState(
        () => _message = switch (vResult) {
          UnlockResult.ok => vTexts.accessPinRemoved,
          UnlockResult.wrong => vTexts.lockWrong,
          UnlockResult.waiting => vTexts.lockWaiting(
            (widget.access.lock.waitLeft.inMilliseconds / 1000).ceil(),
          ),
        },
      );
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return ListenableBuilder(
      listenable: Listenable.merge([widget.access.lock, widget.access.readOnly]),
      builder: (pContext, _) {
        final vEnabled = widget.access.lock.enabled;

        return AnalysisCard(
          icon: Icons.lock_outline,
          color: HomeColors.of(pContext).warning,
          title: vTexts.accessTitle,
          children: [
            const SizedBox(height: 8),
            ExpandableText(vTexts.accessHint),
            SwitchListTile(
              key: const Key('access-read-only'),
              contentPadding: EdgeInsets.zero,
              title: Text(vTexts.accessReadOnly),
              subtitle: Text(vTexts.accessReadOnlyHelp),
              value: widget.access.readOnly.on,
              onChanged: (pOn) => _readOnly(pOn: pOn),
            ),
            TextField(
              key: const Key('access-pin'),
              controller: _pin,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: pinMaxLength,
              decoration: InputDecoration(
                labelText: vEnabled ? vTexts.accessPinCurrent : vTexts.accessPinNew,
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                if (!vEnabled)
                  FilledButton(
                    key: const Key('access-pin-set'),
                    onPressed: _set,
                    child: ActionLabel(Icons.check, vTexts.accessPinSet),
                  )
                else ...[
                  OutlinedButton(
                    key: const Key('access-pin-remove'),
                    onPressed: _remove,
                    child: ActionLabel(Icons.delete_outline, vTexts.accessPinRemove),
                  ),
                  FilledButton.tonal(
                    key: const Key('access-lock-now'),
                    onPressed: widget.access.lock.lockNow,
                    child: ActionLabel(Icons.lock_outline, vTexts.accessLockNow),
                  ),
                ],
              ],
            ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_message!, key: const Key('access-message')),
              ),
          ],
        );
      },
    );
  }
}
