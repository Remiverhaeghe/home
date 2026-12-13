import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/dashboard_prefs.dart';
import '../state/dashboard_prefs_controller.dart';
import 'action_label.dart';

String dashBlockLabel(AppLocalizations pTexts, DashBlock pBlock) => switch (pBlock) {
  DashBlock.today => pTexts.dashBlockToday,
  DashBlock.weather => pTexts.dashBlockWeather,
  DashBlock.sun => pTexts.dashBlockSun,
  DashBlock.saint => pTexts.dashBlockSaint,
  DashBlock.house => pTexts.dashBlockHouse,
  DashBlock.alerts => pTexts.dashBlockAlerts,
  DashBlock.attention => pTexts.dashBlockAttention,
  DashBlock.advice => pTexts.dashBlockAdvice,
  DashBlock.heating => pTexts.dashBlockHeating,
  DashBlock.budget => pTexts.dashBlockBudget,
  DashBlock.rooms => pTexts.dashBlockRooms,
  DashBlock.curves => pTexts.dashBlockCurves,
  DashBlock.ac => pTexts.dashBlockAc,
  DashBlock.status => pTexts.dashBlockStatus,
  DashBlock.cold => pTexts.dashBlockCold,
  DashBlock.plan => pTexts.dashBlockPlan,
  DashBlock.quick => pTexts.dashBlockQuick,
  DashBlock.running => pTexts.dashBlockRunning,
  DashBlock.favorites => pTexts.dashBlockFavorites,
};

String startScreenLabel(AppLocalizations pTexts, StartScreen pScreen) => switch (pScreen) {
  StartScreen.home => pTexts.navHome,
  StartScreen.sensors => pTexts.navDevices,
  StartScreen.rooms => pTexts.navRooms,
  StartScreen.settings => pTexts.navMenu,
};

/// Choix des blocs de l'accueil : interrupteur pour chacun, flèches pour l'ordre des blocs montrés.
class DashboardOptionsSheet extends StatelessWidget {
  const DashboardOptionsSheet({super.key, required this.controller});

  final DashboardPrefsController controller;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return ListenableBuilder(
      listenable: controller,
      builder: (pContext, _) {
        final vShown = controller.prefs.shown;
        final vOrder = [
          ...vShown,
          for (final vBlock in DashBlock.values)
            if (!vShown.contains(vBlock)) vBlock,
        ];

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text(
                    vTexts.dashOptionsTitle,
                    style: Theme.of(pContext).textTheme.titleMedium,
                  ),
                  subtitle: Text(vTexts.dashOptionsHelp),
                ),
                for (final vBlock in vOrder)
                  SwitchListTile(
                    key: Key('dash-option-${vBlock.name}'),
                    title: Text(dashBlockLabel(vTexts, vBlock)),
                    value: vShown.contains(vBlock),
                    onChanged: (pOn) => controller.setShown(vBlock, pShown: pOn),
                    secondary: vShown.contains(vBlock)
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                key: Key('dash-up-${vBlock.name}'),
                                tooltip: vTexts.dashMoveUp,
                                icon: const Icon(Icons.arrow_upward),
                                onPressed: vShown.first == vBlock
                                    ? null
                                    : () => controller.move(vBlock, -1),
                              ),
                              IconButton(
                                key: Key('dash-down-${vBlock.name}'),
                                tooltip: vTexts.dashMoveDown,
                                icon: const Icon(Icons.arrow_downward),
                                onPressed: vShown.last == vBlock
                                    ? null
                                    : () => controller.move(vBlock, 1),
                              ),
                            ],
                          )
                        : null,
                  ),
                ListTile(
                  title: Text(
                    vTexts.dashStartTitle,
                    style: Theme.of(pContext).textTheme.titleMedium,
                  ),
                ),
                for (final vScreen in StartScreen.values)
                  ListTile(
                    key: Key('dash-start-${vScreen.name}'),
                    title: Text(startScreenLabel(vTexts, vScreen)),
                    trailing: controller.prefs.start == vScreen ? const Icon(Icons.check) : null,
                    onTap: () => controller.setStart(vScreen),
                  ),
                TextButton(
                  key: const Key('dash-reset'),
                  onPressed: controller.reset,
                  child: ActionLabel(Icons.restart_alt, vTexts.dashOptionsReset),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
