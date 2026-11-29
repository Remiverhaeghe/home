import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';

/// Barre du bas de l'appli : Accueil, Capteurs, Réglages. Les trois pages restent construites pour
/// ne rien perdre en changeant d'onglet (défilement, liens de pièce reçus).
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.home,
    required this.sensors,
    required this.settings,
    this.startTab = 0,
  });

  /// Page d'accueil ; reçoit de quoi passer à l'onglet des capteurs.
  final Widget Function(VoidCallback pShowSensors) home;
  final Widget sensors;
  final Widget settings;

  /// Onglet ouvert au démarrage : 0 accueil, 1 capteurs, 2 réglages.
  final int startTab;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _tab = widget.startTab.clamp(0, 2);

  /// Réglages construits à la première visite seulement : ses sections lisent des fichiers.
  late var _settingsSeen = _tab == 2;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          widget.home(() => setState(() => _tab = 1)),
          widget.sensors,
          if (_settingsSeen) widget.settings else const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (pIndex) => setState(() {
          _tab = pIndex;
          _settingsSeen = _settingsSeen || pIndex == 2;
        }),
        destinations: [
          NavigationDestination(
            key: const Key('tab-home'),
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: vTexts.navHome,
          ),
          NavigationDestination(
            key: const Key('tab-sensors'),
            icon: const Icon(Icons.thermostat_outlined),
            selectedIcon: const Icon(Icons.thermostat),
            label: vTexts.navSensors,
          ),
          NavigationDestination(
            key: const Key('tab-settings'),
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: vTexts.navSettings,
          ),
        ],
      ),
    );
  }
}
