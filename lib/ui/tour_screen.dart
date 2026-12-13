import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'action_label.dart';

class _Step {
  const _Step(this.icon, this.title, this.body);

  final IconData icon;
  final String title;
  final String body;
}

List<_Step> _steps(AppLocalizations pTexts) => [
  _Step(Icons.sensors, pTexts.tourSensorsTitle, pTexts.tourSensorsBody),
  _Step(Icons.meeting_room_outlined, pTexts.tourRoomsTitle, pTexts.tourRoomsBody),
  _Step(Icons.ac_unit, pTexts.tourHeatingTitle, pTexts.tourHeatingBody),
  _Step(Icons.event_note_outlined, pTexts.tourPlanTitle, pTexts.tourPlanBody),
  _Step(Icons.health_and_safety_outlined, pTexts.tourReadingTitle, pTexts.tourReadingBody),
];

/// Visite guidée : cinq écrans qui disent à quoi sert chaque grande partie de l'appli.
class TourScreen extends StatefulWidget {
  const TourScreen({super.key});

  @override
  State<TourScreen> createState() => _TourScreenState();
}

class _TourScreenState extends State<TourScreen> {
  final _controller = PageController();
  var _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int pPage) => _controller.animateToPage(
    pPage,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);
    final vSteps = _steps(vTexts);
    final vLast = _page == vSteps.length - 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(vTexts.tourTitle),
        actions: [
          if (!vLast)
            TextButton(
              key: const Key('tour-skip'),
              onPressed: () => Navigator.pop(pContext),
              child: ActionLabel(Icons.close, vTexts.tourSkip),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView(
              controller: _controller,
              onPageChanged: (pPage) => setState(() => _page = pPage),
              children: [
                for (final vStep in vSteps)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(vStep.icon, size: 72, color: vTheme.colorScheme.primary),
                        const SizedBox(height: 24),
                        Text(
                          vStep.title,
                          style: vTheme.textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(vStep.body, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Opacity(
                    opacity: _page == 0 ? 0 : 1,
                    child: TextButton(
                      key: const Key('tour-back'),
                      onPressed: _page == 0 ? null : () => _go(_page - 1),
                      child: ActionLabel(Icons.arrow_back, vTexts.tourBack),
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    vTexts.tourPosition(_page + 1, vSteps.length),
                    key: const Key('tour-position'),
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
                Flexible(
                  child: FilledButton(
                    key: const Key('tour-next'),
                    onPressed: vLast ? () => Navigator.pop(pContext) : () => _go(_page + 1),
                    child: Text(vLast ? vTexts.tourDone : vTexts.tourNext),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
