import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'icon_badge.dart';

/// Haut de l'onglet Appareils : l'entrée vers les capteurs, puis le chauffage s'il y en a.
class DevicesTop extends StatelessWidget {
  const DevicesTop({super.key, required this.openSensors, this.heating});

  /// Ouvre la liste des capteurs.
  final void Function(BuildContext pContext) openSensors;

  /// Entrées des clims, du poêle et du plan ; rien quand la maison n'en a pas.
  final Widget? heating;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              vTexts.devicesSensorsSection,
              style: Theme.of(pContext).textTheme.titleSmall,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              key: const Key('devices-sensors'),
              leading: const IconBadge(icon: Icons.thermostat_outlined, color: DeviceTones.sensor),
              title: Text(vTexts.sensorsTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openSensors(pContext),
            ),
          ),
        ),
        ?heating,
      ],
    );
  }
}
