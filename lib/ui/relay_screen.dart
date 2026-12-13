import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/relay.dart';
import '../logic/relay_state.dart';
import '../state/relay_controller.dart';
import 'action_label.dart';
import 'screen_frame.dart';
import 'units_scope.dart';

/// Un gros bouton par commande. La porte de garage demande toujours confirmation. Garage et Velux
/// ont chacun leur écran ; sans filtre, l'écran montre tous les boutons.
class RelayScreen extends StatelessWidget {
  const RelayScreen({
    super.key,
    required this.controller,
    this.kinds = _all,
    this.embedded = false,
  });

  static const _all = [RelayKind.garage, RelayKind.velux, RelayKind.other];

  /// Écran de la porte de garage.
  const RelayScreen.garage({Key? key, required RelayController controller, bool embedded = false})
    : this(key: key, controller: controller, kinds: const [RelayKind.garage], embedded: embedded);

  /// Écran des Velux, avec les commandes d'un autre genre.
  const RelayScreen.velux({Key? key, required RelayController controller, bool embedded = false})
    : this(
        key: key,
        controller: controller,
        kinds: const [RelayKind.velux, RelayKind.other],
        embedded: embedded,
      );

  final RelayController controller;

  /// Vrai quand l'écran est un onglet d'un écran hôte : sans barre à lui.
  final bool embedded;

  /// Genres de boutons montrés et proposés à l'ajout.
  final List<RelayKind> kinds;

  bool get _garageOnly => kinds.length == 1 && kinds.first == RelayKind.garage;

  bool get _veluxOnly => !kinds.contains(RelayKind.garage) && kinds.contains(RelayKind.velux);

  static IconData iconOf(RelayKind pKind) => switch (pKind) {
    RelayKind.garage => Icons.garage_outlined,
    RelayKind.velux => Icons.roofing,
    RelayKind.other => Icons.touch_app_outlined,
  };

  Future<void> _press(BuildContext pContext, RelayButton pButton) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    if (pButton.needsConfirmation) {
      final vOk = await showDialog<bool>(
        context: pContext,
        builder: (pDialog) => AlertDialog(
          title: Text(vTexts.relayConfirmTitle),
          content: Text(vTexts.relayConfirmBody(pButton.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(pDialog, false),
              child: ActionLabel(Icons.close, vTexts.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(pDialog, true),
              child: ActionLabel(Icons.check, vTexts.relayConfirmGo),
            ),
          ],
        ),
      );
      if (!(vOk ?? false)) {
        return;
      }
    }
    final vResult = await controller.press(pButton);
    // Le dernier message remplace le précédent au lieu de faire la queue derrière lui
    vMessenger.hideCurrentSnackBar();
    vMessenger.showSnackBar(
      SnackBar(
        content: Text(switch (vResult) {
          PressResult.sent => vTexts.relaySent,
          PressResult.tooSoon => vTexts.relayTooSoon,
          PressResult.failed => vTexts.relayFailed,
          PressResult.readOnly => vTexts.readOnlyRefused,
        }),
      ),
    );
  }

  Future<void> _confirmRemove(BuildContext pContext, RelayButton pButton) async {
    final vTexts = AppLocalizations.of(pContext);
    final vOk = await showDialog<bool>(
      context: pContext,
      builder: (pDialog) => AlertDialog(
        content: Text(vTexts.relayRemoveConfirm(pButton.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(pDialog, false),
            child: ActionLabel(Icons.close, vTexts.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(pDialog, true),
            child: ActionLabel(Icons.delete_outline, vTexts.relayRemove),
          ),
        ],
      ),
    );
    if (vOk ?? false) {
      await controller.remove(pButton);
    }
  }

  Future<void> _add(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vButton = await showDialog<RelayButton>(
      context: pContext,
      builder: (_) => _AddDialog(kinds: kinds),
    );
    if (vButton == null) {
      return;
    }
    final vProblem = await controller.add(vButton);
    if (vProblem != null) {
      vMessenger.showSnackBar(
        SnackBar(
          content: Text(switch (vProblem) {
            RelayAddProblem.emptyName => vTexts.relayProblemName,
            RelayAddProblem.notPrivate => vTexts.relayProblemHost,
          }),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTitle = _garageOnly
        ? vTexts.garageTitle
        : _veluxOnly
        ? vTexts.veluxTitle
        : vTexts.relayTitle;
    final vEmpty = _garageOnly
        ? vTexts.garageEmpty
        : _veluxOnly
        ? vTexts.veluxEmpty
        : vTexts.relayEmpty;

    return screenFrame(
      embedded: embedded,
      appBar: AppBar(title: Text(vTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(pContext),
        icon: const Icon(Icons.add),
        label: Text(vTexts.relayAdd),
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (pContext, _) {
          final vButtons = [
            for (final vButton in controller.buttons)
              if (kinds.contains(vButton.kind)) vButton,
          ];
          if (vButtons.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(vEmpty, textAlign: TextAlign.center),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: vButtons.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, pIndex) {
              final vButton = vButtons[pIndex];

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(iconOf(vButton.kind), size: 32),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              vButton.name,
                              style: Theme.of(pContext).textTheme.titleMedium,
                            ),
                          ),
                          IconButton(
                            tooltip: vTexts.relayRemove,
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _confirmRemove(pContext, vButton),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(minimumSize: const Size(96, 56)),
                            onPressed: () => _press(pContext, vButton),
                            child: ActionLabel(Icons.play_arrow, vTexts.relayPress),
                          ),
                        ],
                      ),
                      _EstimateRow(controller: controller, button: vButton),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Où en est la porte ou le Velux d'après les ordres envoyés, avec de quoi corriger l'estimation.
class _EstimateRow extends StatelessWidget {
  const _EstimateRow({required this.controller, required this.button});

  final RelayController controller;
  final RelayButton button;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vEstimate = controller.estimateOf(button);
    final vState = vEstimate.moving
        ? vTexts.relayStateMoving
        : switch (vEstimate.position) {
            RelayPosition.open => vTexts.relayStateOpen,
            RelayPosition.closed => vTexts.relayStateClosed,
            RelayPosition.unknown => vTexts.relayStateUnknown,
          };
    final vConfidence = switch (vEstimate.confidence) {
      RelayConfidence.confirmed => vTexts.relayConfidenceConfirmed,
      RelayConfidence.estimated => vTexts.relayConfidenceEstimated,
      RelayConfidence.doubtful => vTexts.relayConfidenceDoubtful,
    };
    final vSince = vEstimate.since;
    final vLine = vEstimate.position == RelayPosition.unknown || vSince == null
        ? vTexts.relayStateUnknown
        : vTexts.relayStateLine(vState, vConfidence, UnitsScope.of(pContext).time(vSince));

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(vLine, key: Key('relay-state-${button.key}')),
          TextButton(
            key: Key('relay-confirm-open-${button.key}'),
            onPressed: () => controller.confirm(button, RelayPosition.open),
            child: ActionLabel(Icons.check, vTexts.relayConfirmIsOpen),
          ),
          TextButton(
            key: Key('relay-confirm-closed-${button.key}'),
            onPressed: () => controller.confirm(button, RelayPosition.closed),
            child: ActionLabel(Icons.check, vTexts.relayConfirmIsClosed),
          ),
        ],
      ),
    );
  }
}

/// Saisie d'un bouton. Les champs vivent dans cette boîte : ils ne sont détruits qu'avec elle.
class _AddDialog extends StatefulWidget {
  const _AddDialog({required this.kinds});

  final List<RelayKind> kinds;

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  final _name = TextEditingController();
  final _host = TextEditingController();
  final _channel = TextEditingController(text: '0');
  final _pulse = TextEditingController(text: '1');
  final _target = TextEditingController();
  late var _kind = widget.kinds.first;
  var _model = RelayModel.shellyGen2;
  var _action = RelayAction.toggle;
  var _away = RelayAwayPolicy.leave;

  @override
  void dispose() {
    _name.dispose();
    _host.dispose();
    _channel.dispose();
    _pulse.dispose();
    _target.dispose();
    super.dispose();
  }

  String _kindLabel(AppLocalizations pTexts, RelayKind pKind) => switch (pKind) {
    RelayKind.garage => pTexts.relayKindGarage,
    RelayKind.velux => pTexts.relayKindVelux,
    RelayKind.other => pTexts.relayKindOther,
  };

  String _modelLabel(AppLocalizations pTexts, RelayModel pModel) => switch (pModel) {
    RelayModel.shellyGen2 => pTexts.relayModelGen2,
    RelayModel.shellyGen1 => pTexts.relayModelGen1,
  };

  String _actionLabel(AppLocalizations pTexts, RelayAction pAction) => switch (pAction) {
    RelayAction.toggle => pTexts.relayActionToggle,
    RelayAction.open => pTexts.relayActionOpen,
    RelayAction.close => pTexts.relayActionClose,
    RelayAction.stop => pTexts.relayActionStop,
  };

  String _awayLabel(AppLocalizations pTexts, RelayAwayPolicy pPolicy) => switch (pPolicy) {
    RelayAwayPolicy.leave => pTexts.relayAwayLeave,
    RelayAwayPolicy.notify => pTexts.relayAwayNotify,
    RelayAwayPolicy.close => pTexts.relayAwayClose,
  };

  /// La porte de garage ne se ferme jamais seule : seuls « rien » et « prévenir » lui sont offerts.
  List<RelayAwayPolicy> get _awayChoices => [
    for (final vPolicy in RelayAwayPolicy.values)
      if (vPolicy != RelayAwayPolicy.close || _kind != RelayKind.garage) vPolicy,
  ];

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.relayAdd),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: vTexts.relayName),
            ),
            TextField(
              controller: _host,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: vTexts.relayHost),
            ),
            if (widget.kinds.length > 1)
              DropdownButtonFormField<RelayKind>(
                initialValue: _kind,
                decoration: InputDecoration(labelText: vTexts.relayKind),
                items: [
                  for (final vKind in widget.kinds)
                    DropdownMenuItem(value: vKind, child: Text(_kindLabel(vTexts, vKind))),
                ],
                onChanged: (pKind) => setState(() {
                  _kind = pKind ?? _kind;
                  if (_kind == RelayKind.garage && _away == RelayAwayPolicy.close) {
                    _away = RelayAwayPolicy.notify;
                  }
                }),
              ),
            DropdownButtonFormField<RelayModel>(
              initialValue: _model,
              decoration: InputDecoration(labelText: vTexts.relayModel),
              items: [
                for (final vModel in RelayModel.values)
                  DropdownMenuItem(value: vModel, child: Text(_modelLabel(vTexts, vModel))),
              ],
              onChanged: (pModel) => setState(() => _model = pModel ?? _model),
            ),
            DropdownButtonFormField<RelayAction>(
              initialValue: _action,
              decoration: InputDecoration(labelText: vTexts.relayAction),
              items: [
                for (final vAction in RelayAction.values)
                  DropdownMenuItem(value: vAction, child: Text(_actionLabel(vTexts, vAction))),
              ],
              onChanged: (pAction) => setState(() => _action = pAction ?? _action),
            ),
            TextField(
              controller: _target,
              decoration: InputDecoration(
                labelText: vTexts.relayTarget,
                helperText: vTexts.relayTargetHelp,
                helperMaxLines: 3,
              ),
            ),
            DropdownButtonFormField<RelayAwayPolicy>(
              key: const Key('relay-away'),
              initialValue: _away,
              decoration: InputDecoration(
                labelText: vTexts.relayAway,
                helperText: vTexts.relayAwayHelp,
                helperMaxLines: 3,
              ),
              items: [
                for (final vPolicy in _awayChoices)
                  DropdownMenuItem(value: vPolicy, child: Text(_awayLabel(vTexts, vPolicy))),
              ],
              onChanged: (pPolicy) => setState(() => _away = pPolicy ?? _away),
            ),
            TextField(
              controller: _channel,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: vTexts.relayChannel),
            ),
            TextField(
              controller: _pulse,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: vTexts.relayPulse),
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
          onPressed: () => Navigator.pop(
            pContext,
            RelayButton(
              name: _name.text,
              host: _host.text,
              kind: _kind,
              model: _model,
              channel: int.tryParse(_channel.text.trim()) ?? 0,
              pulseSeconds: int.tryParse(_pulse.text.trim()) ?? 1,
              action: _action,
              target: _target.text.trim().isEmpty ? null : _target.text.trim(),
              awayPolicy: _away,
            ),
          ),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}
