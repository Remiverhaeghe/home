import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/dashboard_prefs.dart';

/// Barre du bas de l'appli : Accueil, Capteurs, Pièces, Chauffage, Menu. Pièces et Chauffage
/// n'apparaissent que si l'appli a de quoi les remplir. Les pages restent construites pour ne rien
/// perdre en changeant d'onglet (défilement, liens de pièce reçus) ; Pièces, Chauffage et Menu
/// ne sont construites qu'à la première visite, car leurs sections lisent des fichiers.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.home,
    required this.sensors,
    required this.menu,
    this.rooms,
    this.heating,
    this.startTab = 0,
  });

  /// Page d'accueil ; reçoit de quoi passer à l'onglet des capteurs.
  final Widget Function(VoidCallback pShowSensors) home;
  final Widget sensors;

  /// Onglet du menu : tous les écrans par famille, dont les réglages.
  final Widget menu;

  /// Onglet des pièces ; absent sans maison.
  final Widget? rooms;

  /// Onglet du chauffage ; absent sans climatisation ni poêle.
  final Widget? heating;

  /// Onglet ouvert au démarrage : position dans [StartScreen], 0 accueil, 1 capteurs, 2 pièces,
  /// 3 chauffage, 4 menu. Un onglet absent ramène à l'accueil.
  final int startTab;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late StartScreen _tab = _startScreen();
  final _seen = <StartScreen>{};

  StartScreen _startScreen() {
    final vIndex = widget.startTab.clamp(0, StartScreen.values.length - 1);
    final vScreen = StartScreen.values[vIndex];

    return _present(vScreen) ? vScreen : StartScreen.home;
  }

  bool _present(StartScreen pScreen) => switch (pScreen) {
    StartScreen.rooms => widget.rooms != null,
    StartScreen.heating => widget.heating != null,
    _ => true,
  };

  List<StartScreen> get _tabs => [
    for (final vScreen in StartScreen.values)
      if (_present(vScreen)) vScreen,
  ];

  Widget _page(StartScreen pScreen) => switch (pScreen) {
    StartScreen.home => widget.home(() => setState(() => _tab = StartScreen.sensors)),
    StartScreen.sensors => widget.sensors,
    StartScreen.rooms => widget.rooms ?? const SizedBox.shrink(),
    StartScreen.heating => widget.heating ?? const SizedBox.shrink(),
    StartScreen.settings => widget.menu,
  };

  NavigationDestination _destination(AppLocalizations pTexts, StartScreen pScreen) =>
      switch (pScreen) {
        StartScreen.home => NavigationDestination(
          key: const Key('tab-home'),
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home),
          label: pTexts.navHome,
        ),
        StartScreen.sensors => NavigationDestination(
          key: const Key('tab-sensors'),
          icon: const Icon(Icons.thermostat_outlined),
          selectedIcon: const Icon(Icons.thermostat),
          label: pTexts.navSensors,
        ),
        StartScreen.rooms => NavigationDestination(
          key: const Key('tab-rooms'),
          icon: const Icon(Icons.meeting_room_outlined),
          selectedIcon: const Icon(Icons.meeting_room),
          label: pTexts.navRooms,
        ),
        StartScreen.heating => NavigationDestination(
          key: const Key('tab-heating'),
          icon: const Icon(Icons.local_fire_department_outlined),
          selectedIcon: const Icon(Icons.local_fire_department),
          label: pTexts.navHeating,
        ),
        StartScreen.settings => NavigationDestination(
          key: const Key('tab-menu'),
          icon: const Icon(Icons.apps_outlined),
          selectedIcon: const Icon(Icons.apps),
          label: pTexts.navMenu,
        ),
      };

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTabs = _tabs;
    _seen.add(_tab);

    return Scaffold(
      body: IndexedStack(
        index: vTabs.indexOf(_tab),
        children: [
          for (final vScreen in vTabs)
            // Capteurs et accueil sont toujours construits ; les autres à la première visite
            if (vScreen == StartScreen.home ||
                vScreen == StartScreen.sensors ||
                _seen.contains(vScreen))
              _page(vScreen)
            else
              const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: vTabs.indexOf(_tab),
        onDestinationSelected: (pIndex) => setState(() => _tab = vTabs[pIndex]),
        destinations: [for (final vScreen in vTabs) _destination(vTexts, vScreen)],
      ),
    );
  }
}
