import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../logic/plan_backdrop.dart';
import '../logic/plan_items.dart';
import '../state/plan_devices.dart';
import '../state/house_plan_controller.dart';
import 'action_label.dart';
import 'house_screen.dart';
import 'place_list_scope.dart';
import 'plan_heat.dart';
import 'units_scope.dart';
import 'plan_device_marker.dart';
import 'file_pickers.dart';
import '../logic/plan_badges.dart';
import 'plan_badge_marker.dart';
import 'plan_backdrop_sheet.dart';
import 'plan_device_sheet.dart';
import 'plan_item_sheet.dart';
import 'plan_item_view.dart';
import 'plan_measures_screen.dart';
import 'plan_iso_view.dart';
import 'plan_room_dialogs.dart';
import 'plan_room_sheet.dart';
import 'expandable_text.dart';

/// Plan de la maison, étage par étage : on glisse les pièces, on touche une pièce pour la régler.
class HousePlanScreen extends StatefulWidget {
  const HousePlanScreen({
    super.key,
    required this.controller,
    required this.house,
    this.link,
    this.saveFile,
    this.pickImage = pickGalleryImage,
    this.badges,
  });

  final HousePlanController controller;

  /// Pastilles d'alerte de chaque pièce (gel, fenêtre ouverte, Velux sous la pluie), recalculées à
  /// chaque dessin ; sans lui, le plan n'en montre pas.
  final Map<String, PlanBadge> Function()? badges;

  /// Pièces déjà saisies, pour « Repartir de mes pièces ».
  final House house;

  /// Enregistre l'image du plan ; sans lui, le bouton d'export n'apparaît pas.
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;

  /// Choix de l'image de fond dans la galerie.
  final ImageBytesPicker pickImage;

  /// Appareils connus, leur état en direct et leurs commandes ; sans lui, le plan se dessine sans
  /// appareils.
  final PlanDevicesLink? link;

  @override
  State<HousePlanScreen> createState() => _HousePlanScreenState();
}

class _HousePlanScreenState extends State<HousePlanScreen> {
  int? _floor;
  final _exportKey = GlobalKey();
  var _iso = false;
  var _tint = PlanTint.none;

  /// Température de chaque pièce quand la couleur de température est active.
  var _temps = const <String, double>{};

  /// Déplacement en cours d'une pièce, en pixels.
  String? _dragging;
  var _drag = Offset.zero;

  /// Appareil en cours de déplacement et son décalage, en pixels.
  PlacedDevice? _movingDevice;
  var _deviceDrag = Offset.zero;

  /// Calage de l'image de fond : tant qu'il dure, elle se glisse sous le doigt.
  var _calibrating = false;
  var _backdropDrag = Offset.zero;

  /// Élément en cours de déplacement et son décalage, en pixels.
  int? _movingItem;
  var _itemDrag = Offset.zero;

  List<PlanDeviceInfo> get _infos => widget.link?.infos() ?? const [];

  int _floorShown(HousePlan pPlan) {
    final vFloors = pPlan.floors;

    return _floor != null && vFloors.contains(_floor)
        ? _floor!
        : (vFloors.isEmpty ? 0 : vFloors.first);
  }

  Future<void> _add(int pFloor) async {
    final vChoice = await showRoomDialog(context, floor: pFloor);
    if (vChoice == null || !mounted) {
      return;
    }
    final vList = PlaceListScope.maybeOf(context);
    final vName = vList?.list.canonical(vChoice.name) ?? vChoice.name;
    final vProblem = await widget.controller.addRoom(
      name: vName,
      floor: vChoice.floor,
      width: vChoice.width,
      depth: vChoice.depth,
    );
    if (!mounted) {
      return;
    }
    if (vProblem != null) {
      _say(planProblemText(AppLocalizations.of(context), vProblem));
    } else {
      await vList?.ensure(vName);
      setState(() => _floor = vChoice.floor);
    }
  }

  Future<void> _addItem(int pFloor) async {
    final vKind = await chooseItemKind(context);
    if (vKind == null || !mounted) {
      return;
    }
    final vProblem = await widget.controller.addItem(vKind, floor: pFloor);
    if (vProblem != null && mounted) {
      _say(planProblemText(AppLocalizations.of(context), vProblem));
    }
  }

  Future<void> _itemDropped(PlanItem pItem, double pScale) async {
    final vDelta = _itemDrag;
    setState(() {
      _movingItem = null;
      _itemDrag = Offset.zero;
    });
    final vProblem = await widget.controller.moveItem(
      pItem.id,
      pItem.x + (vDelta.dx / pScale).round(),
      pItem.y + (vDelta.dy / pScale).round(),
    );
    if (vProblem != null && mounted) {
      _say(planProblemText(AppLocalizations.of(context), vProblem));
    }
  }

  void _say(String pMessage) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(pMessage)));

  /// Image PNG de ce qui est affiché (étage à plat ou vue isométrique), sur le fond de l'écran.
  Future<void> _export() async {
    final vBoundary = _exportKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (vBoundary == null) {
      return;
    }
    final vImage = await vBoundary.toImage(pixelRatio: 3);
    final vData = await vImage.toByteData(format: ui.ImageByteFormat.png);
    if (vData == null) {
      return;
    }
    await widget.saveFile!('home-plan.png', vData.buffer.asUint8List());
  }

  Widget _exportable(BuildContext pContext, Widget pChild) => RepaintBoundary(
    key: _exportKey,
    child: ColoredBox(color: Theme.of(pContext).colorScheme.surface, child: pChild),
  );

  Future<void> _reset() async {
    final vTexts = AppLocalizations.of(context);
    if (!await confirmDialog(context, vTexts.housePlanResetConfirm, vTexts.housePlanReset)) {
      return;
    }
    await widget.controller.resetFrom(widget.house);
  }

  /// Remplace le plan par le croquis de la maison, après confirmation quand un plan existe déjà.
  Future<void> _sketch() async {
    final vTexts = AppLocalizations.of(context);
    if (!widget.controller.plan.isEmpty &&
        !await confirmDialog(context, vTexts.housePlanSketchConfirm, vTexts.housePlanSketchApply)) {
      return;
    }
    final vResult = await widget.controller.loadSketch(_infos);
    if (mounted) {
      _say(
        vResult.missing.isEmpty
            ? vTexts.housePlanSketchDone
            : vTexts.housePlanSketchMissing(vResult.missing.join(', ')),
      );
    }
  }

  Future<void> _dropped(PlanRoom pRoom, double pScale) async {
    final vDelta = _drag;
    setState(() {
      _dragging = null;
      _drag = Offset.zero;
    });
    final vProblem = await widget.controller.moveRoom(
      pRoom.name,
      (vDelta.dx / pScale).round(),
      (vDelta.dy / pScale).round(),
    );
    if (vProblem != null && mounted) {
      _say(planProblemText(AppLocalizations.of(context), vProblem));
    }
  }

  Future<void> _deviceDropped(PlacedDevice pDevice, double pScale) async {
    final vDelta = _deviceDrag;
    setState(() {
      _movingDevice = null;
      _deviceDrag = Offset.zero;
    });
    final vProblem = await widget.controller.placeDevice(
      pDevice.kind,
      pDevice.ref,
      floor: pDevice.floor,
      x: pDevice.x + (vDelta.dx / pScale).round(),
      y: pDevice.y + (vDelta.dy / pScale).round(),
    );
    if (vProblem != null && mounted) {
      _say(planProblemText(AppLocalizations.of(context), vProblem));
    }
  }

  /// Met la valeur d'une pièce en texte pour le mode de couleur choisi.
  String Function(double) _tintFormat(BuildContext pContext) =>
      _tint == PlanTint.humidity ? (pValue) => '${pValue.round()} %' : UnitsScope.of(pContext).temp;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return ListenableBuilder(
      listenable: Listenable.merge([widget.controller, ?widget.link?.live]),
      builder: (pContext, _) {
        final vPlan = widget.controller.plan;
        final vFloor = _floorShown(vPlan);
        _temps = switch (_tint) {
          PlanTint.temperature => roomTemperatures(vPlan, _infos),
          PlanTint.humidity => roomHumidities(vPlan, _infos),
          PlanTint.none => const {},
        };

        return Scaffold(
          appBar: AppBar(
            title: Text(vTexts.housePlanOpen),
            actions: [
              if (!vPlan.isEmpty)
                IconButton(
                  key: const Key('plan-iso-toggle'),
                  tooltip: _iso ? vTexts.housePlanFlat : vTexts.housePlanIso,
                  icon: Icon(_iso ? Icons.grid_on : Icons.view_in_ar_outlined),
                  onPressed: () => setState(() => _iso = !_iso),
                ),
              if (!vPlan.isEmpty)
                IconButton(
                  key: const Key('plan-heat-toggle'),
                  tooltip: switch (_tint) {
                    PlanTint.none => vTexts.housePlanHeat,
                    PlanTint.temperature => vTexts.housePlanTintHumidity,
                    PlanTint.humidity => vTexts.housePlanTintOff,
                  },
                  icon: Icon(switch (_tint) {
                    PlanTint.none => Icons.thermostat_outlined,
                    PlanTint.temperature => Icons.thermostat,
                    PlanTint.humidity => Icons.water_drop,
                  }),
                  isSelected: _tint != PlanTint.none,
                  onPressed: () => setState(
                    () => _tint = PlanTint.values[(_tint.index + 1) % PlanTint.values.length],
                  ),
                ),
              if (!vPlan.isEmpty && widget.saveFile != null)
                IconButton(
                  key: const Key('plan-export'),
                  tooltip: vTexts.housePlanExport,
                  icon: const Icon(Icons.ios_share),
                  onPressed: _export,
                ),
              if (!vPlan.isEmpty)
                IconButton(
                  key: const Key('plan-backdrop'),
                  tooltip: vTexts.housePlanBackdrop,
                  icon: const Icon(Icons.image_outlined),
                  onPressed: () => showBackdropSheet(
                    pContext,
                    widget.controller,
                    floor: vFloor,
                    pickImage: widget.pickImage,
                    onCalibrate: () => setState(() => _calibrating = true),
                  ),
                ),
              if (!vPlan.isEmpty)
                IconButton(
                  key: const Key('plan-add-item'),
                  tooltip: vTexts.housePlanAddItem,
                  icon: const Icon(Icons.chair_outlined),
                  onPressed: () => _addItem(vFloor),
                ),
              IconButton(
                key: const Key('plan-sketch'),
                tooltip: vTexts.housePlanSketch,
                icon: const Icon(Icons.draw_outlined),
                onPressed: _sketch,
              ),
              IconButton(
                key: const Key('plan-reset'),
                tooltip: vTexts.housePlanFromRooms,
                icon: const Icon(Icons.refresh),
                onPressed: _reset,
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            key: const Key('plan-add-room'),
            onPressed: () => _add(vFloor),
            icon: const Icon(Icons.add),
            label: Text(vTexts.housePlanAddRoom),
          ),
          body: vPlan.isEmpty
              ? _Empty(onAdd: () => _add(vFloor), onReset: _reset, onSketch: _sketch)
              : _iso
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  children: [
                    _exportable(
                      pContext,
                      PlanIsoView(
                        plan: vPlan,
                        infos: _infos,
                        temps: _temps,
                        tint: _tint,
                        floorName: (pFloor) => floorName(vTexts, pFloor),
                        onRoom: (pRoom) =>
                            showRoomSheet(pContext, widget.controller, pRoom, link: widget.link),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(vTexts.housePlanIsoHint, style: Theme.of(pContext).textTheme.bodySmall),
                    if (_tint != PlanTint.none) ...[
                      const SizedBox(height: 8),
                      PlanHeatLegend(
                        key: const Key('plan-heat-legend'),
                        tint: _tint,
                        format: _tintFormat(pContext),
                      ),
                    ],
                  ],
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final vLevel in vPlan.floors)
                          ChoiceChip(
                            key: Key('plan-floor-$vLevel'),
                            label: Text(floorName(vTexts, vLevel)),
                            selected: vLevel == vFloor,
                            onSelected: (_) => setState(() => _floor = vLevel),
                          ),
                        ActionChip(
                          key: const Key('plan-measures'),
                          avatar: const Icon(Icons.straighten, size: 18),
                          label: Text(vTexts.housePlanMeasures),
                          onPressed: () => Navigator.of(pContext).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  PlanMeasuresScreen(controller: widget.controller, floor: vFloor),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_calibrating) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              vTexts.housePlanBackdropHint,
                              style: Theme.of(pContext).textTheme.bodySmall,
                            ),
                          ),
                          FilledButton(
                            key: const Key('plan-backdrop-done'),
                            onPressed: () => setState(() => _calibrating = false),
                            child: ActionLabel(Icons.check, vTexts.housePlanBackdropDone),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    _exportable(pContext, _canvas(pContext, vPlan, vFloor)),
                    const SizedBox(height: 8),
                    Text(vTexts.housePlanHint, style: Theme.of(pContext).textTheme.bodySmall),
                    if (vPlan.items.any((pItem) => pItem.floor == vFloor))
                      ExpandableText(
                        vTexts.housePlanItemHint,
                        style: Theme.of(pContext).textTheme.bodySmall,
                      ),
                    if (_tint != PlanTint.none) ...[
                      const SizedBox(height: 8),
                      PlanHeatLegend(
                        key: const Key('plan-heat-legend'),
                        tint: _tint,
                        format: _tintFormat(pContext),
                      ),
                    ],
                  ],
                ),
        );
      },
    );
  }

  Widget _canvas(BuildContext pContext, HousePlan pPlan, int pFloor) {
    final vRooms = pPlan.roomsOn(pFloor);
    final vLeft = vRooms.map((pRoom) => pRoom.left).reduce((pA, pB) => pA < pB ? pA : pB);
    final vTop = vRooms.map((pRoom) => pRoom.top).reduce((pA, pB) => pA < pB ? pA : pB);
    final vRight = vRooms.map((pRoom) => pRoom.right).reduce((pA, pB) => pA > pB ? pA : pB);
    final vBottom = vRooms.map((pRoom) => pRoom.bottom).reduce((pA, pB) => pA > pB ? pA : pB);
    const vMargin = 2000;
    final vWidth = vRight - vLeft + 2 * vMargin;
    final vDepth = vBottom - vTop + 2 * vMargin;

    return LayoutBuilder(
      builder: (pContext, pBox) {
        final vScale = pBox.maxWidth / vWidth;
        final vScheme = Theme.of(pContext).colorScheme;

        return SizedBox(
          key: const Key('plan-canvas'),
          width: pBox.maxWidth,
          height: vDepth * vScale,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (final vRoom in vRooms)
                for (var vIndex = 0; vIndex < vRoom.zones.length; vIndex++)
                  _zone(pContext, vRoom, vIndex, vScale, vLeft - vMargin, vTop - vMargin, vScheme),
              if (widget.controller.backdropImage != null &&
                  pPlan.backdrop != null &&
                  pPlan.backdrop!.floor == pFloor)
                _backdrop(
                  widget.controller.backdropImage!,
                  pPlan.backdrop!,
                  vScale,
                  vLeft - vMargin,
                  vTop - vMargin,
                ),
              for (final vItem in pPlan.items)
                if (vItem.floor == pFloor)
                  _item(pContext, vItem, vScale, vLeft - vMargin, vTop - vMargin),
              if (widget.badges != null)
                for (final vRoom in vRooms)
                  if (widget.badges!()[vRoom.name] case final PlanBadge vBadge)
                    planBadgeMarker(
                      pContext,
                      vBadge,
                      pRoom: vRoom.name,
                      pLeft: (vRoom.left - (vLeft - vMargin)) * vScale,
                      pTop: (vRoom.top - (vTop - vMargin)) * vScale,
                      pWidth: (vRoom.right - vRoom.left) * vScale,
                    ),
              for (final vDevice in pPlan.devices)
                if (vDevice.floor == pFloor)
                  _marker(pContext, vDevice, vScale, vLeft - vMargin, vTop - vMargin),
            ],
          ),
        );
      },
    );
  }

  /// Image de fond, par-dessus les pièces et sous les éléments ; elle laisse passer les touchers
  /// sauf pendant le calage.
  Widget _backdrop(
    Uint8List pBytes,
    PlanBackdrop pBackdrop,
    double pScale,
    int pOriginX,
    int pOriginY,
  ) => Positioned(
    left: (pBackdrop.x - pOriginX) * pScale + _backdropDrag.dx,
    top: (pBackdrop.y - pOriginY) * pScale + _backdropDrag.dy,
    width: pBackdrop.width * pScale,
    height: pBackdrop.depth * pScale,
    child: IgnorePointer(
      ignoring: !_calibrating,
      child: GestureDetector(
        key: const Key('plan-backdrop-image'),
        onPanUpdate: (pDetails) => setState(() => _backdropDrag += pDetails.delta),
        onPanEnd: (_) async {
          final vDelta = _backdropDrag;
          setState(() => _backdropDrag = Offset.zero);
          await widget.controller.moveBackdrop(
            (vDelta.dx / pScale).round(),
            (vDelta.dy / pScale).round(),
          );
        },
        child: Opacity(
          opacity: pBackdrop.opacity,
          child: Image.memory(pBytes, fit: BoxFit.fill, gaplessPlayback: true),
        ),
      ),
    ),
  );

  Widget _item(BuildContext pContext, PlanItem pItem, double pScale, int pOriginX, int pOriginY) {
    final vMoving = _movingItem == pItem.id;
    final vShift = vMoving ? _itemDrag : Offset.zero;
    final vWidth = math.max(pItem.footprintWidth * pScale, planItemTouch);
    final vDepth = math.max(pItem.footprintDepth * pScale, planItemTouch);

    return Positioned(
      left: (pItem.x - pOriginX) * pScale + vShift.dx - vWidth / 2,
      top: (pItem.y - pOriginY) * pScale + vShift.dy - vDepth / 2,
      width: vWidth,
      height: vDepth,
      child: GestureDetector(
        key: Key('plan-item-${pItem.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => showItemSheet(pContext, widget.controller, pItem.id),
        onPanStart: (_) => setState(() {
          _movingItem = pItem.id;
          _itemDrag = Offset.zero;
        }),
        onPanUpdate: (pDetails) => setState(() => _itemDrag += pDetails.delta),
        onPanEnd: (_) => _itemDropped(pItem, pScale),
        child: Center(
          child: Tooltip(
            message: pItem.label.isEmpty
                ? planItemName(AppLocalizations.of(pContext), pItem.kind)
                : pItem.label,
            child: PlanItemView(item: pItem, scale: pScale, moving: vMoving),
          ),
        ),
      ),
    );
  }

  Widget _marker(
    BuildContext pContext,
    PlacedDevice pDevice,
    double pScale,
    int pOriginX,
    int pOriginY,
  ) {
    final vMoving = _movingDevice != null && _movingDevice!.isSame(pDevice.kind, pDevice.ref);
    final vShift = vMoving ? _deviceDrag : Offset.zero;
    final vInfo = infoOf(_infos, pDevice);

    return Positioned(
      left: (pDevice.x - pOriginX) * pScale + vShift.dx - planMarkerSize / 2,
      top: (pDevice.y - pOriginY) * pScale + vShift.dy - planMarkerSize / 2,
      width: planMarkerSize,
      height: planMarkerSize,
      child: GestureDetector(
        key: Key('plan-device-${pDevice.kind.name}-${pDevice.ref}'),
        onTap: () => showDeviceSheet(pContext, widget.controller, pDevice, widget.link),
        onPanStart: (_) => setState(() {
          _movingDevice = pDevice;
          _deviceDrag = Offset.zero;
        }),
        onPanUpdate: (pDetails) => setState(() => _deviceDrag += pDetails.delta),
        onPanEnd: (_) => _deviceDropped(pDevice, pScale),
        child: Tooltip(
          message: vInfo?.name ?? pDevice.ref,
          child: PlanMarker(device: pDevice, info: vInfo, moving: vMoving),
        ),
      ),
    );
  }

  Widget _zone(
    BuildContext pContext,
    PlanRoom pRoom,
    int pIndex,
    double pScale,
    int pOriginX,
    int pOriginY,
    ColorScheme pScheme,
  ) {
    final vZone = pRoom.zones[pIndex];
    final vMoving = _dragging == pRoom.name;
    final vShift = vMoving ? _drag : Offset.zero;

    return Positioned(
      left: (vZone.x - pOriginX) * pScale + vShift.dx,
      top: (vZone.y - pOriginY) * pScale + vShift.dy,
      width: vZone.width * pScale,
      height: vZone.depth * pScale,
      child: GestureDetector(
        key: Key('plan-zone-${pRoom.name}-$pIndex'),
        onTap: () => showRoomSheet(pContext, widget.controller, pRoom.name, link: widget.link),
        onPanStart: (_) => setState(() {
          _dragging = pRoom.name;
          _drag = Offset.zero;
        }),
        onPanUpdate: (pDetails) => setState(() => _drag += pDetails.delta),
        onPanEnd: (_) => _dropped(pRoom, pScale),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: vMoving
                ? pScheme.primaryContainer
                : _temps[pRoom.name] == null
                ? pScheme.surfaceContainerHighest
                : planTintColor(_tint, _temps[pRoom.name]!).withValues(alpha: 0.6),
            border: Border.all(color: pScheme.outline, width: vMoving ? 2 : 1),
          ),
          child: Center(
            child: pIndex == 0
                ? Padding(
                    padding: const EdgeInsets.all(2),
                    child: Text(
                      _temps[pRoom.name] == null
                          ? pRoom.name
                          : '${pRoom.name}\n${_tintFormat(pContext)(_temps[pRoom.name]!)}',
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                      style: Theme.of(pContext).textTheme.labelMedium,
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onAdd, required this.onReset, required this.onSketch});

  final VoidCallback onAdd;
  final VoidCallback onReset;
  final VoidCallback onSketch;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(vTexts.housePlanEmpty),
          const SizedBox(height: 12),
          FilledButton(onPressed: onAdd, child: ActionLabel(Icons.add, vTexts.housePlanAddRoom)),
          TextButton(
            key: const Key('plan-empty-sketch'),
            onPressed: onSketch,
            child: ActionLabel(Icons.edit_outlined, vTexts.housePlanSketch),
          ),
          TextButton(
            key: const Key('plan-empty-reset'),
            onPressed: onReset,
            child: ActionLabel(Icons.edit_outlined, vTexts.housePlanFromRooms),
          ),
        ],
      ),
    );
  }
}
