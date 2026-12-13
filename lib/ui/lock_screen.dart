import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/app_lock.dart';
import '../state/access_controls.dart';
import 'action_label.dart';

/// Écran du code d'accès, devant toute l'appli tant qu'elle est verrouillée.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.controller});

  final AppLockController controller;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _pin = TextEditingController();
  UnlockResult? _last;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    final vResult = await widget.controller.unlock(_pin.text);
    if (!mounted) {
      return;
    }
    _pin.clear();
    setState(() => _last = vResult);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vWait = widget.controller.waitLeft;
    final vMessage = switch (_last) {
      UnlockResult.wrong when vWait == Duration.zero => vTexts.lockWrong,
      UnlockResult.wrong ||
      UnlockResult.waiting => vTexts.lockWaiting((vWait.inMilliseconds / 1000).ceil()),
      _ => null,
    };

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.lock_outline, size: 48),
                const SizedBox(height: 16),
                Text(
                  vTexts.lockTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(pContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('lock-pin'),
                  controller: _pin,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: pinMaxLength,
                  autofocus: true,
                  decoration: InputDecoration(labelText: vTexts.lockPinLabel),
                  onSubmitted: (_) => _unlock(),
                ),
                if (vMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      vMessage,
                      key: const Key('lock-message'),
                      style: TextStyle(color: Theme.of(pContext).colorScheme.error),
                    ),
                  ),
                FilledButton(
                  key: const Key('lock-unlock'),
                  onPressed: _unlock,
                  child: ActionLabel(Icons.check, vTexts.lockUnlock),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
