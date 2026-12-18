import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/boost.dart';
import '../state/plan_controller.dart';
import 'boost_dialog.dart';
import 'units_scope.dart';

/// Coup de chaud depuis la carte d'une clim : douche, bain, lessive dans la salle de bain, invité ou
/// enfant malade ailleurs. Seulement quand la clim a sa pièce dans le plan, qui fait le travail.
class ClimBoostButton extends StatelessWidget {
  const ClimBoostButton({
    super.key,
    required this.plan,
    required this.host,
    required this.name,
    this.apply,
    this.clock = DateTime.now,
  });

  final PlanController plan;

  /// Adresse de la clim dans le plan (celle d'une clim Onecta passe par `onectaHostOf`).
  final String host;
  final String name;

  /// Applique le plan tout de suite ; sans lui, le prochain passage du plan s'en charge.
  final Future<void> Function()? apply;
  final DateTime Function() clock;

  Future<void> _open(BuildContext pContext) async {
    final vChoice = await showBoostDialog(
      pContext,
      room: name,
      active: plan.boostOf(host, clock()),
    );
    if (vChoice == null) {
      return;
    }
    final vKind = vChoice.kind;
    if (vKind == null) {
      await plan.stopBoost(host);
    } else {
      await plan.startBoost(host, vKind, vChoice.temp, vChoice.minutes, clock());
    }
    await apply?.call();
  }

  @override
  Widget build(BuildContext pContext) => ListenableBuilder(
    listenable: plan,
    builder: (pContext, _) {
      if (plan.roomOf(host) == null) {
        return const SizedBox.shrink();
      }
      final vTexts = AppLocalizations.of(pContext);
      final vUntil = plan.boostOf(host, clock())?.until;

      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: Key('clim-boost-$host'),
          onPressed: () => _open(pContext),
          icon: Icon(isBathroom(name) ? Icons.bathtub_outlined : Icons.hot_tub_outlined),
          label: Text(
            vUntil == null
                ? (isBathroom(name) ? vTexts.boostOpen : vTexts.boostOpenOther)
                : vTexts.boostActive(UnitsScope.of(pContext).time(vUntil)),
          ),
        ),
      );
    },
  );
}
