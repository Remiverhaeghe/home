import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../logic/plan_scenes.dart';
import '../state/house_plan_controller.dart';
import '../state/plan_devices.dart';
import 'action_label.dart';
import 'units_scope.dart';

/// Scènes d'une pièce : une puce par scène pour la jouer d'un toucher, une croix pour la retirer
/// et un bouton pour en ajouter une.
class PlanScenesRow extends StatelessWidget {
  const PlanScenesRow({
    super.key,
    required this.controller,
    required this.room,
    required this.infos,
    required this.commands,
  });

  final HousePlanController controller;
  final PlanRoom room;
  final List<PlanDeviceInfo> infos;
  final PlanCommands commands;

  Future<void> _run(BuildContext pContext, PlanScene pScene) async {
    final vFailed = await runScene(commands, infos, pScene);
    if (vFailed > 0 && pContext.mounted) {
      ScaffoldMessenger.of(pContext)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(pContext).housePlanGroupFailed(vFailed))),
        );
    }
  }

  Future<void> _add(BuildContext pContext) async {
    final vScene = await showDialog<PlanScene>(
      context: pContext,
      builder: (_) => const _SceneDialog(),
    );
    if (vScene != null) {
      await controller.saveScene(room.name, vScene);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(vTexts.housePlanScenes, style: Theme.of(pContext).textTheme.titleSmall),
        Wrap(
          spacing: 8,
          children: [
            for (final vScene in room.scenes)
              InputChip(
                key: Key('plan-scene-${vScene.name}'),
                avatar: Icon(vScene.on ? Icons.power_settings_new : Icons.power_off_outlined),
                label: Text(
                  [
                    vScene.name,
                    if (vScene.setpoint != null) vUnits.temp(vScene.setpoint!),
                    ?vScene.atLabel,
                  ].join(' '),
                ),
                deleteButtonTooltipMessage: vTexts.housePlanSceneDelete,
                onPressed: () => _run(pContext, vScene),
                onDeleted: () => controller.removeScene(room.name, vScene.name),
              ),
            if (room.scenes.length < maxScenesPerRoom)
              ActionChip(
                key: const Key('plan-scene-add'),
                avatar: const Icon(Icons.add),
                label: Text(vTexts.housePlanSceneAdd),
                onPressed: () => _add(pContext),
              ),
          ],
        ),
      ],
    );
  }
}

class _SceneDialog extends StatefulWidget {
  const _SceneDialog();

  @override
  State<_SceneDialog> createState() => _SceneDialogState();
}

class _SceneDialogState extends State<_SceneDialog> {
  final _name = TextEditingController();
  var _on = true;
  var _setpoint = 21.0;
  int? _at;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _step(double pDelta) => setState(
    () => _setpoint = (_setpoint + pDelta).clamp(sceneSetpointMin, sceneSetpointMax).toDouble(),
  );

  Future<void> _pickTime() async {
    final vPicked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (_at ?? 7 * 60) ~/ 60, minute: (_at ?? 7 * 60) % 60),
    );
    if (vPicked != null) {
      setState(() => _at = vPicked.hour * 60 + vPicked.minute);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.housePlanSceneAdd),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('scene-name'),
            controller: _name,
            autofocus: true,
            decoration: InputDecoration(labelText: vTexts.housePlanSceneName),
            onChanged: (_) => setState(() {}),
          ),
          SwitchListTile(
            key: const Key('scene-on'),
            contentPadding: EdgeInsets.zero,
            title: Text(vTexts.housePlanSceneOn),
            value: _on,
            onChanged: (pValue) => setState(() => _on = pValue),
          ),
          if (_on)
            Row(
              children: [
                Expanded(child: Text(UnitsScope.of(pContext).temp(_setpoint))),
                IconButton(
                  key: const Key('scene-lower'),
                  icon: const Icon(Icons.remove),
                  onPressed: () => _step(-0.5),
                ),
                IconButton(
                  key: const Key('scene-raise'),
                  icon: const Icon(Icons.add),
                  onPressed: () => _step(0.5),
                ),
              ],
            ),
          ListTile(
            key: const Key('scene-at'),
            contentPadding: EdgeInsets.zero,
            title: Text(vTexts.housePlanSceneAt),
            subtitle: Text(
              _at == null
                  ? vTexts.housePlanSceneAtNone
                  : '${(_at! ~/ 60).toString().padLeft(2, '0')}:'
                        '${(_at! % 60).toString().padLeft(2, '0')}',
            ),
            trailing: _at == null
                ? null
                : IconButton(
                    key: const Key('scene-at-clear'),
                    tooltip: vTexts.housePlanSceneAtClear,
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _at = null),
                  ),
            onTap: _pickTime,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          key: const Key('scene-save'),
          onPressed: _name.text.trim().isEmpty
              ? null
              : () => Navigator.pop(
                  pContext,
                  PlanScene(name: _name.text, on: _on, setpoint: _on ? _setpoint : null, at: _at),
                ),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}
