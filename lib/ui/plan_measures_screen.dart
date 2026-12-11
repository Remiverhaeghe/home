import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart';
import '../logic/plan_backdrop.dart';
import '../state/house_plan_controller.dart';
import 'plan_room_dialogs.dart';

/// Mesures réelles des pièces : largeur et profondeur de chaque zone en mètres, la surface qui en
/// résulte, et un aperçu de l'étage avec l'image de fond en filigrane pour contrôler les cotes.
class PlanMeasuresScreen extends StatefulWidget {
  const PlanMeasuresScreen({super.key, required this.controller, required this.floor});

  final HousePlanController controller;
  final int floor;

  @override
  State<PlanMeasuresScreen> createState() => _PlanMeasuresScreenState();
}

class _PlanMeasuresScreenState extends State<PlanMeasuresScreen> {
  /// Zone mise en avant sur l'aperçu : nom de la pièce et indice de la zone.
  (String, int)? _focus;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.housePlanMeasures)),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (pContext, _) {
          final vRooms = widget.controller.plan.roomsOn(widget.floor);
          final vArea = vRooms.fold<double>(0, (pSum, pRoom) => pSum + pRoom.area);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SizedBox(
                height: 220,
                child: _Preview(
                  controller: widget.controller,
                  floor: widget.floor,
                  focus: _focus,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                vTexts.housePlanMeasuresTotal(vArea.toStringAsFixed(1)),
                key: const Key('plan-measures-total'),
                style: Theme.of(pContext).textTheme.titleMedium,
              ),
              Text(vTexts.housePlanMeasuresHint),
              for (final vRoom in vRooms) ...[
                const SizedBox(height: 16),
                Text(
                  '${vRoom.name} · ${vTexts.housePlanMeasuresArea(vRoom.area.toStringAsFixed(1))}',
                  style: Theme.of(pContext).textTheme.titleMedium,
                ),
                for (var vIndex = 0; vIndex < vRoom.zones.length; vIndex++)
                  _ZoneRow(
                    key: ValueKey('${vRoom.name}-$vIndex-${vRoom.zones[vIndex].width}'
                        '-${vRoom.zones[vIndex].depth}'),
                    controller: widget.controller,
                    room: vRoom.name,
                    index: vIndex,
                    onFocus: () => setState(() => _focus = (vRoom.name, vIndex)),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ZoneRow extends StatefulWidget {
  const _ZoneRow({
    super.key,
    required this.controller,
    required this.room,
    required this.index,
    required this.onFocus,
  });

  final HousePlanController controller;
  final String room;
  final int index;
  final VoidCallback onFocus;

  @override
  State<_ZoneRow> createState() => _ZoneRowState();
}

String _meters(int pMillimeters) =>
    (pMillimeters / 1000).toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll('.', ',');

class _ZoneRowState extends State<_ZoneRow> {
  late final PlanZone _zone = widget.controller.plan.roomNamed(widget.room)!.zones[widget.index];
  late final TextEditingController _width = TextEditingController(text: _meters(_zone.width));
  late final TextEditingController _depth = TextEditingController(text: _meters(_zone.depth));

  @override
  void dispose() {
    _width.dispose();
    _depth.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vWidth = parseMeters(_width.text);
    final vDepth = parseMeters(_depth.text);
    if (vWidth == null || vDepth == null) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.housePlanProblemBadSize)));

      return;
    }
    final vProblem = await widget.controller.resizeZone(
      widget.room,
      widget.index,
      vWidth,
      vDepth,
    );
    if (vProblem != null) {
      vMessenger.showSnackBar(SnackBar(content: Text(planProblemText(vTexts, vProblem))));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vKey = '${widget.room}-${widget.index}';

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: Key('plan-measure-width-$vKey'),
              controller: _width,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: vTexts.housePlanMeasuresWidth),
              onTap: widget.onFocus,
              onSubmitted: (_) => _apply(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: Key('plan-measure-depth-$vKey'),
              controller: _depth,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: vTexts.housePlanMeasuresDepth),
              onTap: widget.onFocus,
              onSubmitted: (_) => _apply(),
            ),
          ),
          IconButton(
            key: Key('plan-measure-apply-$vKey'),
            tooltip: vTexts.housePlanMeasuresApply,
            icon: const Icon(Icons.check),
            onPressed: _apply,
          ),
        ],
      ),
    );
  }
}

/// Étage vu de dessus, avec l'image de fond en filigrane et la zone choisie en relief.
class _Preview extends StatelessWidget {
  const _Preview({required this.controller, required this.floor, required this.focus});

  final HousePlanController controller;
  final int floor;
  final (String, int)? focus;

  @override
  Widget build(BuildContext pContext) {
    final vRooms = controller.plan.roomsOn(floor);
    if (vRooms.isEmpty) {
      return const SizedBox.shrink();
    }
    final vBackdrop = controller.plan.backdrop?.floor == floor ? controller.plan.backdrop : null;
    final vImage = vBackdrop == null ? null : controller.backdropImage;
    var vLeft = vRooms.map((pRoom) => pRoom.left).reduce((pA, pB) => pA < pB ? pA : pB);
    var vTop = vRooms.map((pRoom) => pRoom.top).reduce((pA, pB) => pA < pB ? pA : pB);
    var vRight = vRooms.map((pRoom) => pRoom.right).reduce((pA, pB) => pA > pB ? pA : pB);
    var vBottom = vRooms.map((pRoom) => pRoom.bottom).reduce((pA, pB) => pA > pB ? pA : pB);
    if (vBackdrop != null && vImage != null) {
      vLeft = vLeft < vBackdrop.x ? vLeft : vBackdrop.x;
      vTop = vTop < vBackdrop.y ? vTop : vBackdrop.y;
      vRight = vRight > vBackdrop.x + vBackdrop.width ? vRight : vBackdrop.x + vBackdrop.width;
      vBottom = vBottom > vBackdrop.y + vBackdrop.depth ? vBottom : vBackdrop.y + vBackdrop.depth;
    }

    return LayoutBuilder(
      builder: (pContext, pBox) {
        final vScale = _fit(pBox, vRight - vLeft, vBottom - vTop);
        final vColor = Theme.of(pContext).colorScheme;

        return Stack(
          children: [
            if (vBackdrop != null && vImage != null)
              _placed(
                vBackdrop.x - vLeft,
                vBackdrop.y - vTop,
                vBackdrop.width,
                vBackdrop.depth,
                vScale,
                Opacity(
                  key: const Key('plan-measures-backdrop'),
                  opacity: _faint(vBackdrop),
                  child: Image.memory(vImage, fit: BoxFit.fill, gaplessPlayback: true),
                ),
              ),
            for (final vRoom in vRooms)
              for (var vIndex = 0; vIndex < vRoom.zones.length; vIndex++)
                _placed(
                  vRoom.zones[vIndex].x - vLeft,
                  vRoom.zones[vIndex].y - vTop,
                  vRoom.zones[vIndex].width,
                  vRoom.zones[vIndex].depth,
                  vScale,
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: focus == (vRoom.name, vIndex)
                          ? vColor.primary.withValues(alpha: 0.25)
                          : null,
                      border: Border.all(
                        color: focus == (vRoom.name, vIndex) ? vColor.primary : vColor.outline,
                        width: focus == (vRoom.name, vIndex) ? 2 : 1,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        vRoom.name,
                        style: Theme.of(pContext).textTheme.labelSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  /// Le fond reste discret pour qu'on lise les cotes par-dessus.
  double _faint(PlanBackdrop pBackdrop) => pBackdrop.opacity.clamp(0.1, 0.4).toDouble();

  double _fit(BoxConstraints pBox, int pWidth, int pDepth) {
    final vByWidth = pBox.maxWidth / pWidth;
    final vByDepth = pBox.maxHeight / pDepth;

    return vByWidth < vByDepth ? vByWidth : vByDepth;
  }

  Widget _placed(int pX, int pY, int pWidth, int pDepth, double pScale, Widget pChild) =>
      Positioned(
        left: pX * pScale,
        top: pY * pScale,
        width: pWidth * pScale,
        height: pDepth * pScale,
        child: pChild,
      );
}
