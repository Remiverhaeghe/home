import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/home_indicators.dart';
import '../logic/sensor_list.dart';
import '../state/list_prefs_controller.dart';
import 'action_label.dart';
import 'dashboard_title.dart';
import 'home_indicators_strip.dart';

String sortLabel(AppLocalizations pTexts, ListSort pSort) => switch (pSort) {
  ListSort.place => pTexts.sortPlace,
  ListSort.name => pTexts.sortName,
  ListSort.warmest => pTexts.sortWarmest,
  ListSort.coolest => pTexts.sortCoolest,
  ListSort.mostHumid => pTexts.sortMostHumid,
  ListSort.freshest => pTexts.sortFreshest,
};

String filterLabel(AppLocalizations pTexts, ListFilter pFilter) => switch (pFilter) {
  ListFilter.all => pTexts.filterAll,
  ListFilter.favorites => pTexts.filterFavorites,
  ListFilter.fresh => pTexts.filterFresh,
  ListFilter.unplaced => pTexts.filterUnplaced,
};

/// Feuille du bas pour choisir le tri, le filtre et le regroupement de la liste des capteurs.
class ListOptionsSheet extends StatelessWidget {
  const ListOptionsSheet({super.key, required this.controller});

  final ListPrefsController controller;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;

    return SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (pContext, _) {
          final vPrefs = controller.prefs;

          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            children: [
              Text(vTexts.listOptionsSort, style: vTheme.titleMedium),
              Wrap(
                spacing: 8,
                children: [
                  for (final vSort in ListSort.values)
                    ChoiceChip(
                      key: Key('sort-${vSort.name}'),
                      label: Text(sortLabel(vTexts, vSort)),
                      selected: vPrefs.sort == vSort,
                      onSelected: (_) => controller.setSort(vSort),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(vTexts.listOptionsFilter, style: vTheme.titleMedium),
              Wrap(
                spacing: 8,
                children: [
                  for (final vFilter in ListFilter.values)
                    ChoiceChip(
                      key: Key('filter-${vFilter.name}'),
                      label: Text(filterLabel(vTexts, vFilter)),
                      selected: vPrefs.filter == vFilter,
                      onSelected: (_) => controller.setFilter(vFilter),
                    ),
                ],
              ),
              SwitchListTile(
                key: const Key('list-grouped'),
                contentPadding: EdgeInsets.zero,
                title: Text(vTexts.listOptionsGrouped),
                value: vPrefs.grouped,
                onChanged: (pValue) => controller.setGrouped(pGrouped: pValue),
              ),
              const SizedBox(height: 8),
              DashboardTitle(
                icon: Icons.dashboard_customize_outlined,
                text: vTexts.indicatorsTitle,
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final vKind in HomeIndicator.values)
                    FilterChip(
                      key: Key('indicator-choice-${vKind.name}'),
                      label: Text(indicatorLabel(vTexts, vKind)),
                      selected: vPrefs.indicators.contains(vKind),
                      onSelected: (_) async {
                        final vMessenger = ScaffoldMessenger.of(pContext);
                        if (!await controller.toggleIndicator(vKind)) {
                          vMessenger.showSnackBar(SnackBar(content: Text(vTexts.indicatorsFull)));
                        }
                      },
                    ),
                ],
              ),
              if (vPrefs.isCustom)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const Key('list-reset'),
                    onPressed: controller.reset,
                    child: ActionLabel(Icons.restart_alt, vTexts.listOptionsReset),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
