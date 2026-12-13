import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/room_icons.dart';
import '../state/room_icons_controller.dart';
import 'action_label.dart';

/// Icône de chaque [RoomIconKey].
IconData roomIconData(RoomIconKey pKey) => switch (pKey) {
  RoomIconKey.living => Icons.weekend_outlined,
  RoomIconKey.bedroom => Icons.bed_outlined,
  RoomIconKey.kids => Icons.child_care_outlined,
  RoomIconKey.kitchen => Icons.kitchen_outlined,
  RoomIconKey.dining => Icons.restaurant_outlined,
  RoomIconKey.bathroom => Icons.bathtub_outlined,
  RoomIconKey.toilet => Icons.wc_outlined,
  RoomIconKey.office => Icons.desk_outlined,
  RoomIconKey.garage => Icons.garage_outlined,
  RoomIconKey.cellar => Icons.warehouse_outlined,
  RoomIconKey.attic => Icons.roofing_outlined,
  RoomIconKey.hall => Icons.door_front_door_outlined,
  RoomIconKey.laundry => Icons.local_laundry_service_outlined,
  RoomIconKey.gym => Icons.fitness_center_outlined,
  RoomIconKey.terrace => Icons.deck_outlined,
  RoomIconKey.garden => Icons.yard_outlined,
  RoomIconKey.stairs => Icons.stairs_outlined,
  RoomIconKey.library => Icons.menu_book_outlined,
  RoomIconKey.pantry => Icons.inventory_2_outlined,
  RoomIconKey.boiler => Icons.hvac_outlined,
  RoomIconKey.outside => Icons.park_outlined,
  RoomIconKey.other => Icons.home_outlined,
};

/// Nom de chaque icône, pour le sélecteur et le lecteur d'écran.
String roomIconName(AppLocalizations pTexts, RoomIconKey pKey) => switch (pKey) {
  RoomIconKey.living => pTexts.roomIconLiving,
  RoomIconKey.bedroom => pTexts.roomIconBedroom,
  RoomIconKey.kids => pTexts.roomIconKids,
  RoomIconKey.kitchen => pTexts.roomIconKitchen,
  RoomIconKey.dining => pTexts.roomIconDining,
  RoomIconKey.bathroom => pTexts.roomIconBathroom,
  RoomIconKey.toilet => pTexts.roomIconToilet,
  RoomIconKey.office => pTexts.roomIconOffice,
  RoomIconKey.garage => pTexts.roomIconGarage,
  RoomIconKey.cellar => pTexts.roomIconCellar,
  RoomIconKey.attic => pTexts.roomIconAttic,
  RoomIconKey.hall => pTexts.roomIconHall,
  RoomIconKey.laundry => pTexts.roomIconLaundry,
  RoomIconKey.gym => pTexts.roomIconGym,
  RoomIconKey.terrace => pTexts.roomIconTerrace,
  RoomIconKey.garden => pTexts.roomIconGarden,
  RoomIconKey.stairs => pTexts.roomIconStairs,
  RoomIconKey.library => pTexts.roomIconLibrary,
  RoomIconKey.pantry => pTexts.roomIconPantry,
  RoomIconKey.boiler => pTexts.roomIconBoiler,
  RoomIconKey.outside => pTexts.roomIconOutside,
  RoomIconKey.other => pTexts.roomIconOther,
};

/// Rend les icônes de pièces disponibles à tous les écrans ; sans elle, l'icône évoquée par le nom.
class RoomIconsScope extends InheritedNotifier<RoomIconsController> {
  const RoomIconsScope({super.key, required RoomIconsController controller, required super.child})
    : super(notifier: controller);

  static RoomIconsController? maybeOf(BuildContext pContext) =>
      pContext.dependOnInheritedWidgetOfExactType<RoomIconsScope>()?.notifier;
}

/// L'icône d'une pièce, à mettre à côté de son nom.
class RoomIcon extends StatelessWidget {
  const RoomIcon(this.room, {super.key, this.size = 20, this.color});

  final String room;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext pContext) {
    final vKey = RoomIconsScope.maybeOf(pContext)?.iconOf(room) ?? guessRoomIcon(room);

    return Icon(
      roomIconData(vKey),
      size: size,
      color: color ?? Theme.of(pContext).colorScheme.onSurfaceVariant,
    );
  }
}

/// Feuille de choix de l'icône d'une pièce : toutes les icônes, ou retour à celle que le nom évoque.
Future<void> showRoomIconPicker(BuildContext pContext, String pRoom) async {
  final vController = RoomIconsScope.maybeOf(pContext);
  if (vController == null) {
    return;
  }
  final vTexts = AppLocalizations.of(pContext);
  final vChosen = await showModalBottomSheet<Object>(
    context: pContext,
    isScrollControlled: true,
    builder: (pSheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(vTexts.roomIconTitle(pRoom), style: Theme.of(pSheet).textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final vKey in RoomIconKey.values)
                  ChoiceChip(
                    key: Key('room-icon-${vKey.name}'),
                    avatar: Icon(roomIconData(vKey), size: 18),
                    label: Text(roomIconName(vTexts, vKey)),
                    selected: vController.chosenOf(pRoom) == vKey,
                    onSelected: (_) => Navigator.of(pSheet).pop(vKey),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('room-icon-auto'),
              onPressed: () => Navigator.of(pSheet).pop(false),
              child: ActionLabel(Icons.auto_awesome, vTexts.roomIconAuto),
            ),
          ],
        ),
      ),
    ),
  );
  if (vChosen is RoomIconKey) {
    await vController.choose(pRoom, vChosen);
  } else if (vChosen == false) {
    await vController.choose(pRoom, null);
  }
}
