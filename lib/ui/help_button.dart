import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';

/// Les écrans qui ont une aide.
enum HelpTopic { sensors, heating, plan, reading }

({String title, String body}) _helpOf(AppLocalizations pTexts, HelpTopic pTopic) =>
    switch (pTopic) {
      HelpTopic.sensors => (title: pTexts.helpSensorsTitle, body: pTexts.helpSensorsBody),
      HelpTopic.heating => (title: pTexts.helpHeatingTitle, body: pTexts.helpHeatingBody),
      HelpTopic.plan => (title: pTexts.helpPlanTitle, body: pTexts.helpPlanBody),
      HelpTopic.reading => (title: pTexts.helpReadingTitle, body: pTexts.helpReadingBody),
    };

/// Ouvre l'aide de l'écran dans une feuille du bas.
Future<void> showHelp(BuildContext pContext, HelpTopic pTopic) {
  final vHelp = _helpOf(AppLocalizations.of(pContext), pTopic);

  return showModalBottomSheet<void>(
    context: pContext,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (pSheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(vHelp.title, style: Theme.of(pSheet).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(vHelp.body, key: const Key('help-body')),
          ],
        ),
      ),
    ),
  );
}

/// Bouton « ? » de la barre d'un écran : ouvre en bas de l'écran ce qu'il faut savoir sur lui.
class HelpButton extends StatelessWidget {
  const HelpButton({super.key, required this.topic});

  final HelpTopic topic;

  @override
  Widget build(BuildContext pContext) => IconButton(
    key: Key('help-${topic.name}'),
    tooltip: AppLocalizations.of(pContext).helpOpen,
    icon: const Icon(Icons.help_outline),
    onPressed: () => showHelp(pContext, topic),
  );
}
