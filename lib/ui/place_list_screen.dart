import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/house_plan.dart';
import '../logic/place_list.dart';
import '../state/house_controller.dart';
import '../state/house_plan_controller.dart';
import '../state/place_list_controller.dart';
import 'place_name_dialog.dart';
import 'plan_room_dialogs.dart';

String _problemText(AppLocalizations pTexts, PlaceProblem pProblem) => switch (pProblem) {
  PlaceProblem.empty => pTexts.placeProblemEmpty,
  PlaceProblem.duplicate => pTexts.placeProblemDuplicate,
  PlaceProblem.unknown => pTexts.placeProblemUnknown,
};

/// Liste des lieux : on y ajoute, renomme, retire et range les noms de pièces proposés partout.
class PlaceListScreen extends StatelessWidget {
  const PlaceListScreen({super.key, required this.controller, this.house, this.plan});

  final PlaceListController controller;

  /// Pour compter les capteurs de chaque lieu et les renommer avec lui.
  final HouseController? house;
  final HousePlanController? plan;

  void _say(BuildContext pContext, PlaceProblem? pProblem) {
    if (pProblem != null) {
      ScaffoldMessenger.of(pContext)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(_problemText(AppLocalizations.of(pContext), pProblem))),
        );
    }
  }

  Future<void> _add(BuildContext pContext) async {
    final vName = await showPlaceNameDialog(
      pContext,
      title: AppLocalizations.of(pContext).placeListAdd,
    );
    if (vName == null) {
      return;
    }
    final vProblem = await controller.add(vName);
    if (pContext.mounted) {
      _say(pContext, vProblem);
    }
  }

  /// Le nouveau nom se propage aux capteurs et au plan, pour que la liste, les capteurs et le plan
  /// parlent des mêmes pièces.
  Future<void> _rename(BuildContext pContext, String pFrom) async {
    final vName = await showPlaceNameDialog(
      pContext,
      title: AppLocalizations.of(pContext).placeListRename,
      initial: pFrom,
    );
    if (vName == null) {
      return;
    }
    final vProblem = await controller.rename(pFrom, vName);
    if (vProblem == null) {
      await house?.renameRoom(pFrom, vName.trim());
      // Un plan qui n'a pas cette pièce, ou qui a déjà le nouveau nom, reste tel quel
      await plan?.renameRoom(pFrom, vName.trim());
    }
    if (pContext.mounted) {
      _say(pContext, vProblem);
    }
  }

  Future<void> _defaults(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    if (await confirmDialog(
      pContext,
      vTexts.placeListDefaultsConfirm,
      vTexts.placeListDefaultsGo,
    )) {
      for (final vName in [...controller.list.names]) {
        await controller.remove(vName);
      }
      for (final vName in defaultPlaceNames) {
        await controller.add(vName);
      }
    }
  }

  /// Pièces des capteurs et du plan qui ne sont pas dans la liste.
  List<String> _unlisted() => controller.list.unlisted([
    for (final vPlace in house?.house.places.values ?? const <SensorPlace>[])
      if (!vPlace.outdoor) vPlace.room,
    for (final vRoom in plan?.plan.rooms ?? const <PlanRoom>[]) vRoom.name,
  ]);

  int _sensorsIn(String pName) {
    final vKey = pName.toLowerCase();

    return house?.house.places.values
            .where((pPlace) => pPlace.room.trim().toLowerCase() == vKey)
            .length ??
        0;
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return ListenableBuilder(
      listenable: Listenable.merge([controller, ?house, ?plan]),
      builder: (pContext, _) {
        final vNames = controller.list.names;

        return Scaffold(
          appBar: AppBar(
            title: Text(vTexts.placeListTitle),
            actions: [
              IconButton(
                key: const Key('place-defaults'),
                tooltip: vTexts.placeListDefaults,
                icon: const Icon(Icons.restore),
                onPressed: () => _defaults(pContext),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            key: const Key('place-add'),
            onPressed: () => _add(pContext),
            icon: const Icon(Icons.add),
            label: Text(vTexts.placeListAdd),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Text(
                  vNames.isEmpty ? vTexts.placeListEmpty : vTexts.placeListHint,
                  style: Theme.of(pContext).textTheme.bodySmall,
                ),
              ),
              if (_unlisted().isNotEmpty)
                Card(
                  key: const Key('place-unlisted'),
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(vTexts.placeListUnlisted),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final vName in _unlisted())
                              ActionChip(
                                key: Key('place-unlisted-$vName'),
                                avatar: const Icon(Icons.add, size: 18),
                                label: Text(vName),
                                onPressed: () => controller.add(vName),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: ReorderableListView(
                  padding: const EdgeInsets.only(bottom: 96),
                  // onReorderItem donne déjà l'index d'arrivée corrigé ; `move` attend l'ancienne convention
                  onReorderItem: (pFrom, pTo) =>
                      controller.move(pFrom, pTo > pFrom ? pTo + 1 : pTo),
                  children: [
                    for (final vName in vNames)
                      ListTile(
                        key: Key('place-row-$vName'),
                        title: Text(vName),
                        subtitle: Text(vTexts.placeListUsed(_sensorsIn(vName))),
                        onTap: () => _rename(pContext, vName),
                        trailing: Padding(
                          padding: const EdgeInsets.only(right: 32),
                          child: IconButton(
                            key: Key('place-delete-$vName'),
                            tooltip: vTexts.placeListDelete,
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              await controller.remove(vName);
                              if (pContext.mounted) {
                                ScaffoldMessenger.of(pContext)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(content: Text(vTexts.placeListDeleteNote)),
                                  );
                              }
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
