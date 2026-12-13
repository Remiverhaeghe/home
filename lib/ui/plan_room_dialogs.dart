import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/house_plan.dart';
import 'action_label.dart';
import 'house_screen.dart';
import 'place_list_scope.dart';
import 'room_name_field.dart';

/// Message d'un refus du plan.
String planProblemText(AppLocalizations pTexts, PlanProblem pProblem) => switch (pProblem) {
  PlanProblem.emptyName => pTexts.housePlanProblemEmptyName,
  PlanProblem.duplicateName => pTexts.housePlanProblemDuplicateName,
  PlanProblem.badSize => pTexts.housePlanProblemBadSize,
  PlanProblem.overlap => pTexts.housePlanProblemOverlap,
  PlanProblem.unknownRoom => pTexts.housePlanProblemUnknownRoom,
  PlanProblem.outsideRoom => pTexts.housePlanProblemOutsideRoom,
};

/// Longueur en mètres, sans zéros inutiles, avec la virgule ou le point de la langue.
String metersText(BuildContext pContext, int pMillimeters) =>
    NumberFormat('0.##', Localizations.localeOf(pContext).toString()).format(pMillimeters / 1000);

typedef RoomChoice = ({String name, int floor, int width, int depth});

/// Nouvelle pièce : nom, étage et dimensions. Null si on renonce.
Future<RoomChoice?> showRoomDialog(BuildContext pContext, {required int floor}) =>
    showDialog<RoomChoice>(
      context: pContext,
      builder: (_) => _RoomDialog(floor: floor),
    );

class _RoomDialog extends StatefulWidget {
  const _RoomDialog({required this.floor});

  final int floor;

  @override
  State<_RoomDialog> createState() => _RoomDialogState();
}

class _RoomDialogState extends State<_RoomDialog> {
  final _name = TextEditingController();
  final _width = TextEditingController(text: '4');
  final _depth = TextEditingController(text: '3');
  late var _floor = widget.floor;

  @override
  void dispose() {
    _name.dispose();
    _width.dispose();
    _depth.dispose();
    super.dispose();
  }

  RoomChoice? get _choice {
    final vWidth = parseMeters(_width.text);
    final vDepth = parseMeters(_depth.text);
    if (_name.text.trim().isEmpty || vWidth == null || vDepth == null) {
      return null;
    }

    return (name: _name.text.trim(), floor: _floor, width: vWidth, depth: vDepth);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.housePlanAddRoom),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RoomNameField(
              fieldKey: const Key('plan-room-name'),
              controller: _name,
              suggestions: PlaceListScope.maybeOf(pContext)?.list.names ?? const [],
              label: vTexts.housePlanRoomName,
              autofocus: true,
              onChanged: () => setState(() {}),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              key: const Key('plan-room-floor'),
              initialValue: _floor,
              decoration: InputDecoration(labelText: vTexts.housePlanFloor),
              items: [
                for (final vLevel in floorLevels)
                  DropdownMenuItem(value: vLevel, child: Text(floorName(vTexts, vLevel))),
              ],
              onChanged: (pLevel) => setState(() => _floor = pLevel ?? _floor),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('plan-room-width'),
                    controller: _width,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: vTexts.housePlanWidth),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('plan-room-depth'),
                    controller: _depth,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: vTexts.housePlanDepth),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          key: const Key('plan-dialog-save'),
          onPressed: _choice == null ? null : () => Navigator.pop(pContext, _choice),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}

typedef ZoneChoice = ({String name, int width, int depth});

/// Zone d'une pièce : nom facultatif et dimensions. Null si on renonce.
Future<ZoneChoice?> showZoneDialog(
  BuildContext pContext, {
  String name = '',
  int width = 3000,
  int depth = 3000,
}) => showDialog<ZoneChoice>(
  context: pContext,
  builder: (_) => _ZoneDialog(name: name, width: width, depth: depth),
);

class _ZoneDialog extends StatefulWidget {
  const _ZoneDialog({required this.name, required this.width, required this.depth});

  final String name;
  final int width;
  final int depth;

  @override
  State<_ZoneDialog> createState() => _ZoneDialogState();
}

class _ZoneDialogState extends State<_ZoneDialog> {
  late final _name = TextEditingController(text: widget.name);
  late final _width = TextEditingController(text: metersText(context, widget.width));
  late final _depth = TextEditingController(text: metersText(context, widget.depth));

  @override
  void dispose() {
    _name.dispose();
    _width.dispose();
    _depth.dispose();
    super.dispose();
  }

  ZoneChoice? get _choice {
    final vWidth = parseMeters(_width.text);
    final vDepth = parseMeters(_depth.text);

    return vWidth == null || vDepth == null
        ? null
        : (name: _name.text.trim(), width: vWidth, depth: vDepth);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.housePlanZones),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('plan-zone-name'),
              controller: _name,
              decoration: InputDecoration(labelText: vTexts.housePlanZoneName),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('plan-zone-width'),
                    controller: _width,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: vTexts.housePlanWidth),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('plan-zone-depth'),
                    controller: _depth,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: vTexts.housePlanDepth),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          key: const Key('plan-dialog-save'),
          onPressed: _choice == null ? null : () => Navigator.pop(pContext, _choice),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}

/// Nouveau nom d'une pièce. Null si on renonce.
Future<String?> showNameDialog(BuildContext pContext, String pInitial) => showDialog<String>(
  context: pContext,
  builder: (_) => _NameDialog(initial: pInitial),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.housePlanRename),
      content: RoomNameField(
        fieldKey: const Key('plan-rename-field'),
        controller: _name,
        suggestions: PlaceListScope.maybeOf(pContext)?.list.names ?? const [],
        label: vTexts.housePlanRoomName,
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          key: const Key('plan-dialog-save'),
          onPressed: () => Navigator.pop(pContext, _name.text),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}

/// Confirmation d'une suppression ; vrai quand on confirme.
Future<bool> confirmDialog(BuildContext pContext, String pMessage, String pAction) async {
  final vTexts = AppLocalizations.of(pContext);

  return await showDialog<bool>(
        context: pContext,
        builder: (pDialog) => AlertDialog(
          content: Text(pMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(pDialog, false),
              child: ActionLabel(Icons.close, vTexts.cancel),
            ),
            FilledButton(
              key: const Key('plan-confirm'),
              onPressed: () => Navigator.pop(pDialog, true),
              child: Text(pAction),
            ),
          ],
        ),
      ) ??
      false;
}
