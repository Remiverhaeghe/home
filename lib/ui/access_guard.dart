import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../state/access_controls.dart';
import 'lock_screen.dart';

/// Devant l'appli : l'écran de code tant qu'elle est verrouillée, et le bandeau de lecture seule.
class AccessGuard extends StatelessWidget {
  const AccessGuard({super.key, required this.access, required this.child});

  final AccessControls access;
  final Widget child;

  @override
  Widget build(BuildContext pContext) => ListenableBuilder(
    listenable: Listenable.merge([access.lock, access.readOnly]),
    builder: (pContext, _) {
      if (access.lock.locked) {
        return LockScreen(controller: access.lock);
      }
      if (!access.readOnly.on) {
        return child;
      }

      return Column(
        children: [
          Expanded(child: child),
          Material(
            color: Theme.of(pContext).colorScheme.secondaryContainer,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  AppLocalizations.of(pContext).readOnlyBanner,
                  key: const Key('read-only-banner'),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
