import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/plan_backdrop.dart';
import '../logic/plan_backdrop_ops.dart';
import '../state/house_plan_controller.dart';
import 'action_label.dart';
import 'file_pickers.dart';
import 'plan_room_dialogs.dart';

/// Hauteur divisée par largeur d'une image, null quand elle ne se lit pas.
Future<double?> imageAspect(Uint8List pBytes) async {
  try {
    final vCodec = await ui.instantiateImageCodec(pBytes);
    final vFrame = await vCodec.getNextFrame();
    final vWidth = vFrame.image.width;
    final vHeight = vFrame.image.height;
    vFrame.image.dispose();
    vCodec.dispose();

    return vWidth == 0 ? null : vHeight / vWidth;
  } on Object {
    return null;
  }
}

/// Feuille de l'image de fond : choisir l'image, la rendre transparente, régler sa largeur, la
/// recaler sur les pièces ou la glisser à la main, la retirer.
Future<void> showBackdropSheet(
  BuildContext pContext,
  HousePlanController pController, {
  required int floor,
  required ImageBytesPicker pickImage,
  required VoidCallback onCalibrate,
}) => showModalBottomSheet<void>(
  context: pContext,
  isScrollControlled: true,
  builder: (_) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(pContext).bottom),
    child: _BackdropSheet(
      controller: pController,
      floor: floor,
      pickImage: pickImage,
      onCalibrate: onCalibrate,
    ),
  ),
);

class _BackdropSheet extends StatefulWidget {
  const _BackdropSheet({
    required this.controller,
    required this.floor,
    required this.pickImage,
    required this.onCalibrate,
  });

  final HousePlanController controller;
  final int floor;
  final ImageBytesPicker pickImage;
  final VoidCallback onCalibrate;

  @override
  State<_BackdropSheet> createState() => _BackdropSheetState();
}

class _BackdropSheetState extends State<_BackdropSheet> {
  final _width = TextEditingController();
  PlanBackdrop? _shown;

  @override
  void dispose() {
    _width.dispose();
    super.dispose();
  }

  void _say(String pMessage) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(pMessage)));

  Future<void> _pick() async {
    final vTexts = AppLocalizations.of(context);
    final vBytes = await widget.pickImage();
    if (vBytes == null || !mounted) {
      return;
    }
    final vAspect = await imageAspect(vBytes);
    if (!mounted) {
      return;
    }
    if (vAspect == null || vAspect < backdropMinAspect || vAspect > backdropMaxAspect) {
      _say(vTexts.housePlanBackdropBad);

      return;
    }
    await widget.controller.setBackdrop(vBytes, vAspect, floor: widget.floor);
  }

  Future<void> _apply() async {
    final vWidth = parseBackdropMeters(_width.text);
    if (vWidth == null) {
      _say(AppLocalizations.of(context).housePlanProblemBadSize);

      return;
    }
    await widget.controller.resizeBackdrop(vWidth);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (pContext, _) {
        final vBackdrop = widget.controller.plan.backdrop;
        if (vBackdrop != null && _shown?.width != vBackdrop.width) {
          _width.text = metersText(pContext, vBackdrop.width);
        }
        _shown = vBackdrop;

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(vTexts.housePlanBackdrop, style: Theme.of(pContext).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (vBackdrop == null)
                  FilledButton.icon(
                    key: const Key('plan-backdrop-pick'),
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(vTexts.housePlanBackdropPick),
                    onPressed: _pick,
                  )
                else ...[
                  Text(vTexts.housePlanBackdropOpacity),
                  Slider(
                    key: const Key('plan-backdrop-opacity'),
                    value: vBackdrop.opacity,
                    min: backdropMinOpacity,
                    max: backdropMaxOpacity,
                    onChanged: widget.controller.setBackdropOpacity,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('plan-backdrop-width'),
                          controller: _width,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: vTexts.housePlanBackdropWidth),
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.tonal(
                        key: const Key('plan-backdrop-apply'),
                        onPressed: _apply,
                        child: ActionLabel(Icons.check, vTexts.housePlanBackdropApply),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('plan-backdrop-fit'),
                        icon: const Icon(Icons.fit_screen_outlined),
                        label: Text(vTexts.housePlanBackdropFit),
                        onPressed: widget.controller.fitBackdrop,
                      ),
                      OutlinedButton.icon(
                        key: const Key('plan-backdrop-calibrate'),
                        icon: const Icon(Icons.open_with),
                        label: Text(vTexts.housePlanBackdropMove),
                        onPressed: () {
                          widget.onCalibrate();
                          Navigator.pop(pContext);
                        },
                      ),
                      OutlinedButton.icon(
                        key: const Key('plan-backdrop-change'),
                        icon: const Icon(Icons.swap_horiz),
                        label: Text(vTexts.housePlanBackdropChange),
                        onPressed: _pick,
                      ),
                      TextButton.icon(
                        key: const Key('plan-backdrop-remove'),
                        icon: const Icon(Icons.delete_outline),
                        label: Text(vTexts.housePlanBackdropRemove),
                        onPressed: () async {
                          await widget.controller.clearBackdrop();
                          if (pContext.mounted) {
                            Navigator.pop(pContext);
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
