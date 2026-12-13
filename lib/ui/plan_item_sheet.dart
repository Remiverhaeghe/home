import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/plan_item_ops.dart';
import '../logic/plan_items.dart';
import '../state/house_plan_controller.dart';
import 'action_label.dart';
import 'plan_room_dialogs.dart';

String planItemName(AppLocalizations pTexts, PlanItemKind pKind) => switch (pKind) {
  PlanItemKind.rectTable => pTexts.planItemRectTable,
  PlanItemKind.roundTable => pTexts.planItemRoundTable,
  PlanItemKind.chair => pTexts.planItemChair,
  PlanItemKind.sofa => pTexts.planItemSofa,
  PlanItemKind.bed => pTexts.planItemBed,
  PlanItemKind.shelf => pTexts.planItemShelf,
  PlanItemKind.stairs => pTexts.planItemStairs,
  PlanItemKind.airConditioner => pTexts.planItemAirConditioner,
  PlanItemKind.pelletStove => pTexts.planItemPelletStove,
  PlanItemKind.door => pTexts.planItemDoor,
  PlanItemKind.doubleDoor => pTexts.planItemDoubleDoor,
  PlanItemKind.window => pTexts.planItemWindow,
  PlanItemKind.frenchDoor => pTexts.planItemFrenchDoor,
  PlanItemKind.bayWindow => pTexts.planItemBayWindow,
  PlanItemKind.other => pTexts.planItemOther,
};

IconData planItemIcon(PlanItemKind pKind) => switch (pKind) {
  PlanItemKind.rectTable => Icons.table_restaurant_outlined,
  PlanItemKind.roundTable => Icons.circle_outlined,
  PlanItemKind.chair => Icons.chair_alt_outlined,
  PlanItemKind.sofa => Icons.weekend_outlined,
  PlanItemKind.bed => Icons.bed_outlined,
  PlanItemKind.shelf => Icons.shelves,
  PlanItemKind.stairs => Icons.stairs_outlined,
  PlanItemKind.airConditioner => Icons.ac_unit,
  PlanItemKind.pelletStove => Icons.local_fire_department_outlined,
  PlanItemKind.door => Icons.door_front_door_outlined,
  PlanItemKind.doubleDoor => Icons.door_sliding_outlined,
  PlanItemKind.window => Icons.window_outlined,
  PlanItemKind.frenchDoor => Icons.sensor_door_outlined,
  PlanItemKind.bayWindow => Icons.balcony_outlined,
  PlanItemKind.other => Icons.category_outlined,
};

/// Liste de ce qu'on peut ajouter, rangée en meubles, équipements, portes et fenêtres ; null si on
/// renonce.
Future<PlanItemKind?> chooseItemKind(BuildContext pContext) => showModalBottomSheet<PlanItemKind>(
  context: pContext,
  isScrollControlled: true,
  builder: (pSheet) {
    final vTexts = AppLocalizations.of(pSheet);
    final vGroups = [
      (
        vTexts.housePlanItemFurniture,
        const [
          PlanItemKind.rectTable,
          PlanItemKind.roundTable,
          PlanItemKind.chair,
          PlanItemKind.sofa,
          PlanItemKind.bed,
          PlanItemKind.shelf,
          PlanItemKind.other,
        ],
      ),
      (
        vTexts.housePlanItemEquipment,
        const [PlanItemKind.stairs, PlanItemKind.airConditioner, PlanItemKind.pelletStove],
      ),
      (
        vTexts.housePlanItemOpenings,
        const [
          PlanItemKind.door,
          PlanItemKind.doubleDoor,
          PlanItemKind.window,
          PlanItemKind.frenchDoor,
          PlanItemKind.bayWindow,
        ],
      ),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final vGroup in vGroups) ...[
              Text(vGroup.$1, style: Theme.of(pSheet).textTheme.titleSmall),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final vKind in vGroup.$2)
                    ActionChip(
                      key: Key('plan-item-kind-${vKind.name}'),
                      avatar: Icon(planItemIcon(vKind), size: 18),
                      label: Text(planItemName(vTexts, vKind)),
                      onPressed: () => Navigator.pop(pSheet, vKind),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  },
);

/// Feuille d'un élément posé : pivoter, régler la taille et le nom, ou le retirer du plan.
Future<void> showItemSheet(BuildContext pContext, HousePlanController pController, int pId) =>
    showModalBottomSheet<void>(
      context: pContext,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(pContext).bottom),
        child: _ItemSheet(controller: pController, id: pId),
      ),
    );

class _ItemSheet extends StatefulWidget {
  const _ItemSheet({required this.controller, required this.id});

  final HousePlanController controller;
  final int id;

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  late final TextEditingController _width;
  late final TextEditingController _depth;
  late final TextEditingController _label;
  bool _filled = false;

  @override
  void initState() {
    super.initState();
    _width = TextEditingController();
    _depth = TextEditingController();
    _label = TextEditingController();
  }

  @override
  void dispose() {
    _width.dispose();
    _depth.dispose();
    _label.dispose();
    super.dispose();
  }

  /// Remplit les champs une seule fois, avec la taille et le nom actuels.
  void _fill(PlanItem pItem) {
    if (_filled) {
      return;
    }
    _filled = true;
    _width.text = metersText(context, pItem.width);
    _depth.text = metersText(context, pItem.depth);
    _label.text = pItem.label;
  }

  Future<void> _save(PlanItem pItem) async {
    final vTexts = AppLocalizations.of(context);
    final vWidth = parseItemMeters(_width.text);
    final vDepth = pItem.kind.isOpening ? pItem.depth : parseItemMeters(_depth.text);
    if (vWidth == null || vDepth == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(vTexts.housePlanProblemBadSize)));

      return;
    }
    await widget.controller.resizeItem(widget.id, vWidth, vDepth);
    await widget.controller.relabelItem(widget.id, _label.text);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (pContext, _) {
        final vItem = widget.controller.plan.itemById(widget.id);
        if (vItem == null) {
          return const SizedBox(height: 1);
        }
        _fill(vItem);

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vItem.label.isEmpty ? planItemName(vTexts, vItem.kind) : vItem.label,
                  style: Theme.of(pContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('plan-item-label'),
                  controller: _label,
                  decoration: InputDecoration(labelText: vTexts.housePlanItemLabel),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('plan-item-width'),
                        controller: _width,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: vTexts.housePlanItemWidth),
                      ),
                    ),
                    if (!vItem.kind.isOpening) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          key: const Key('plan-item-depth'),
                          controller: _depth,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: vTexts.housePlanItemDepth),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    if (!vItem.kind.isOpening)
                      OutlinedButton.icon(
                        key: const Key('plan-item-rotate'),
                        icon: const Icon(Icons.rotate_90_degrees_cw_outlined),
                        label: Text(vTexts.housePlanItemRotate),
                        onPressed: () => widget.controller.rotateItem(widget.id),
                      ),
                    OutlinedButton.icon(
                      key: const Key('plan-item-duplicate'),
                      icon: const Icon(Icons.copy_outlined),
                      label: Text(vTexts.housePlanItemDuplicate),
                      onPressed: () async {
                        final vProblem = await widget.controller.duplicateItem(widget.id);
                        if (vProblem != null && pContext.mounted) {
                          ScaffoldMessenger.of(pContext)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(content: Text(planProblemText(vTexts, vProblem))),
                            );
                        }
                      },
                    ),
                    TextButton.icon(
                      key: const Key('plan-item-remove'),
                      icon: const Icon(Icons.delete_outline),
                      label: Text(vTexts.housePlanItemRemove),
                      onPressed: () async {
                        await widget.controller.removeItem(widget.id);
                        if (pContext.mounted) {
                          Navigator.pop(pContext);
                        }
                      },
                    ),
                    FilledButton(
                      key: const Key('plan-item-save'),
                      onPressed: () => _save(vItem),
                      child: ActionLabel(Icons.check, vTexts.save),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
