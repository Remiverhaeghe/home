import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../logic/plan_items.dart';
import '../logic/plan_iso.dart';
import 'plan_heat.dart';

/// Vue isométrique du plan : les étages l'un au-dessus de l'autre, pièces à murs bas, appareils en
/// pastilles. Un toucher sur une pièce l'ouvre.
class PlanIsoView extends StatelessWidget {
  const PlanIsoView({
    super.key,
    required this.plan,
    required this.infos,
    required this.floorName,
    required this.onRoom,
    this.temps = const {},
    this.tint = PlanTint.temperature,
  });

  final HousePlan plan;
  final List<PlanDeviceInfo> infos;

  /// Température de chaque pièce, pour la colorer ; vide sans couleur de température.
  final Map<String, double> temps;
  final PlanTint tint;

  /// Nom d'un étage, déjà traduit.
  final String Function(int pFloor) floorName;
  final void Function(String pRoom) onRoom;

  @override
  Widget build(BuildContext pContext) {
    final vLayout = isoLayout(plan);
    if (vLayout.isEmpty) {
      return const SizedBox.shrink();
    }
    final vScheme = Theme.of(pContext).colorScheme;
    final vStyle = Theme.of(pContext).textTheme.labelMedium ?? const TextStyle();

    return LayoutBuilder(
      builder: (pContext, pBox) {
        const vPad = 24.0;
        final vScale = (pBox.maxWidth - 2 * vPad) / vLayout.width;

        final vTexts = AppLocalizations.of(pContext);
        final vCanvas = GestureDetector(
          key: const Key('plan-iso'),
          onTapUp: (pDetails) {
            final vRoom = isoRoomAt(
              plan,
              vLayout,
              (pDetails.localPosition.dx - vPad) / vScale + vLayout.minU,
              (pDetails.localPosition.dy - vPad) / vScale + vLayout.minV,
            );
            if (vRoom != null) {
              onRoom(vRoom.name);
            }
          },
          child: CustomPaint(
            size: Size(pBox.maxWidth, vLayout.height * vScale + 2 * vPad),
            painter: _IsoPainter(
              plan: plan,
              layout: vLayout,
              scale: vScale,
              pad: vPad,
              scheme: vScheme,
              style: vStyle,
              onDevices: {
                for (final vInfo in infos)
                  if (vInfo.on == true) '${vInfo.kind.name}/${vInfo.ref}',
              },
              floorName: floorName,
              temps: temps,
              tint: tint,
            ),
          ),
        );

        // Le dessin n'a pas de pièces à toucher pour un lecteur d'écran : chaque pièce devient une
        // action du menu de l'élément.
        return Semantics(
          container: true,
          label: vTexts.housePlanIso,
          hint: vTexts.housePlanIsoHint,
          customSemanticsActions: {
            for (final vRoom in plan.rooms)
              CustomSemanticsAction(label: vRoom.name): () => onRoom(vRoom.name),
          },
          child: ExcludeSemantics(child: vCanvas),
        );
      },
    );
  }
}

class _IsoPainter extends CustomPainter {
  _IsoPainter({
    required this.plan,
    required this.layout,
    required this.scale,
    required this.pad,
    required this.scheme,
    required this.style,
    required this.onDevices,
    required this.floorName,
    required this.temps,
    required this.tint,
  });

  final HousePlan plan;
  final IsoLayout layout;
  final double scale;
  final double pad;
  final ColorScheme scheme;
  final TextStyle style;
  final Set<String> onDevices;
  final Map<String, double> temps;
  final PlanTint tint;
  final String Function(int pFloor) floorName;

  Offset _screen(IsoPoint pPoint) =>
      Offset((pPoint.u - layout.minU) * scale + pad, (pPoint.v - layout.minV) * scale + pad);

  Path _polygon(List<IsoPoint> pPoints) {
    final vPath = Path()..addPolygon([for (final vPoint in pPoints) _screen(vPoint)], true);

    return vPath;
  }

  void _label(Canvas pCanvas, String pText, Offset pAt, {TextStyle? style}) {
    final vPainter = TextPainter(
      text: TextSpan(
        text: pText,
        style: style ?? this.style.copyWith(color: scheme.onSurface),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 140);
    vPainter.paint(pCanvas, pAt - Offset(vPainter.width / 2, vPainter.height / 2));
  }

  @override
  void paint(Canvas pCanvas, Size pSize) {
    final vEdge = Paint()
      ..style = PaintingStyle.stroke
      ..color = scheme.outline
      ..strokeWidth = 1;
    for (final vFloor in layout.floors) {
      final vZones = [
        for (final vRoom in plan.roomsOn(vFloor.floor))
          for (final vZone in vRoom.zones) (vRoom, vZone),
      ]..sort((pA, pB) => (pA.$2.right + pA.$2.bottom).compareTo(pB.$2.right + pB.$2.bottom));
      for (final (vRoom, vZone) in vZones) {
        final vRight = [
          layout.point(vFloor, vZone.right, vZone.y),
          layout.point(vFloor, vZone.right, vZone.bottom),
          layout.point(vFloor, vZone.right, vZone.bottom, isoWall),
          layout.point(vFloor, vZone.right, vZone.y, isoWall),
        ];
        final vFront = [
          layout.point(vFloor, vZone.x, vZone.bottom),
          layout.point(vFloor, vZone.right, vZone.bottom),
          layout.point(vFloor, vZone.right, vZone.bottom, isoWall),
          layout.point(vFloor, vZone.x, vZone.bottom, isoWall),
        ];
        pCanvas
          ..drawPath(_polygon(vRight), Paint()..color = scheme.outlineVariant)
          ..drawPath(_polygon(vFront), Paint()..color = scheme.outline)
          ..drawPath(
            _polygon(layout.top(vFloor, vZone)),
            Paint()
              ..color = temps[vRoom.name] == null
                  ? scheme.surfaceContainerHighest
                  : planTintColor(tint, temps[vRoom.name]!).withValues(alpha: 0.7),
          )
          ..drawPath(_polygon(layout.top(vFloor, vZone)), vEdge);
        if (vRoom.zones.first == vZone) {
          final vCenter = layout.point(
            vFloor,
            vZone.x + vZone.width / 2,
            vZone.y + vZone.depth / 2,
          );
          _label(pCanvas, vRoom.name, _screen(vCenter));
        }
      }
      _items(pCanvas, vFloor, vEdge);
      for (final vDevice in plan.devices.where((pDevice) => pDevice.floor == vFloor.floor)) {
        final vAt = _screen(layout.point(vFloor, vDevice.x, vDevice.y));
        final vOn = onDevices.contains('${vDevice.kind.name}/${vDevice.ref}');
        pCanvas
          ..drawCircle(vAt, 6, Paint()..color = vOn ? scheme.primary : scheme.secondaryContainer)
          ..drawCircle(vAt, 6, vEdge);
      }
      final vTop = _screen(IsoPoint(layout.minU, vFloor.minV));
      _label(
        pCanvas,
        floorName(vFloor.floor),
        Offset(pad + 30, vTop.dy + 6),
        style: style.copyWith(color: scheme.primary, fontWeight: FontWeight.bold),
      );
    }
  }

  /// Meubles en petits blocs posés sur le sol, du fond vers l'avant ; portes et fenêtres en bande
  /// colorée sur le mur.
  void _items(Canvas pCanvas, IsoFloor pFloor, Paint pEdge) {
    final vItems = plan.items.where((pItem) => pItem.floor == pFloor.floor).toList()
      ..sort((pA, pB) => (pA.x + pA.y).compareTo(pB.x + pB.y));
    for (final vItem in vItems) {
      if (vItem.kind.isOpening) {
        final vSpan = isoOpeningSpan(vItem);
        final vWindow =
            vItem.kind == PlanItemKind.window || vItem.kind == PlanItemKind.bayWindow;
        pCanvas.drawPath(
          _polygon([
            layout.point(pFloor, vSpan.x0, vSpan.y0, vSpan.bottom),
            layout.point(pFloor, vSpan.x1, vSpan.y1, vSpan.bottom),
            layout.point(pFloor, vSpan.x1, vSpan.y1, vSpan.top),
            layout.point(pFloor, vSpan.x0, vSpan.y0, vSpan.top),
          ]),
          Paint()..color = vWindow ? scheme.tertiary : scheme.secondary,
        );
        continue;
      }
      final vBox = isoItemBox(vItem);
      final vHeight = isoItemHeight(vItem.kind);
      final vRight = [
        layout.point(pFloor, vBox.right, vBox.top, vHeight),
        layout.point(pFloor, vBox.right, vBox.bottom, vHeight),
        layout.point(pFloor, vBox.right, vBox.bottom),
        layout.point(pFloor, vBox.right, vBox.top),
      ];
      final vFront = [
        layout.point(pFloor, vBox.left, vBox.bottom, vHeight),
        layout.point(pFloor, vBox.right, vBox.bottom, vHeight),
        layout.point(pFloor, vBox.right, vBox.bottom),
        layout.point(pFloor, vBox.left, vBox.bottom),
      ];
      final vTop = [
        layout.point(pFloor, vBox.left, vBox.top, vHeight),
        layout.point(pFloor, vBox.right, vBox.top, vHeight),
        layout.point(pFloor, vBox.right, vBox.bottom, vHeight),
        layout.point(pFloor, vBox.left, vBox.bottom, vHeight),
      ];
      pCanvas
        ..drawPath(_polygon(vRight), Paint()..color = scheme.primaryContainer)
        ..drawPath(_polygon(vFront), Paint()..color = scheme.secondaryContainer)
        ..drawPath(_polygon(vTop), Paint()..color = scheme.surface)
        ..drawPath(_polygon(vTop), pEdge);
    }
  }

  @override
  bool shouldRepaint(_IsoPainter pOld) =>
      pOld.plan != plan ||
      pOld.scale != scale ||
      !mapEquals(pOld.temps, temps) ||
      pOld.tint != tint ||
      pOld.scheme != scheme ||
      !_sameSet(pOld.onDevices, onDevices);

  bool _sameSet(Set<String> pA, Set<String> pB) => pA.length == pB.length && pA.containsAll(pB);
}
