import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/plan_devices.dart';
import '../logic/dashboard_prefs.dart';
import '../state/dashboard_prefs_controller.dart';
import '../state/plan_devices.dart';
import 'dashboard_title.dart';
import 'device_controls.dart';
import 'plan_device_marker.dart';

/// Appareils de la pièce sur sa fiche : état en direct et commandes à portée, sans passer par le
/// plan ni par l'onglet Appareils. Rien n'est montré sans appareil.
class RoomDevicesSection extends StatelessWidget {
  const RoomDevicesSection({
    super.key,
    required this.devices,
    required this.commands,
    this.favorites,
  });

  final List<PlanDeviceInfo> devices;
  final PlanCommands commands;

  /// Favoris de l'accueil ; sans eux, pas d'étoile.
  final DashboardPrefsController? favorites;

  static String _key(PlanDeviceInfo pInfo) => deviceFavorite(pInfo.kind.name, pInfo.ref);

  @override
  Widget build(BuildContext pContext) {
    if (devices.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);

    return Column(
      key: const Key('room-devices'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardTitle(icon: Icons.devices_other, text: vTexts.roomDevicesTitle),
        for (final vInfo in devices)
          Card(
            key: Key('room-device-${vInfo.ref}'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(planDeviceIcon(vInfo, vInfo.kind)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(vInfo.name, style: Theme.of(pContext).textTheme.titleSmall),
                      ),
                      if (favorites != null)
                        IconButton(
                          key: Key('room-device-${vInfo.ref}-favorite'),
                          tooltip: favorites!.isFavorite(_key(vInfo))
                              ? vTexts.favoriteUnpin
                              : vTexts.favoritePin,
                          icon: Icon(
                            favorites!.isFavorite(_key(vInfo)) ? Icons.star : Icons.star_outline,
                          ),
                          onPressed: () => favorites!.toggleFavorite(_key(vInfo)),
                        ),
                    ],
                  ),
                  Text(planDeviceLine(pContext, vInfo)),
                  DeviceControls(
                    info: vInfo,
                    commands: commands,
                    keyPrefix: 'room-device-${vInfo.ref}',
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}
