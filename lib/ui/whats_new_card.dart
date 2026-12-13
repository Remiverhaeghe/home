import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/release_notes.dart';
import '../logic/whats_new.dart';
import '../storage/seen_news_store.dart';
import 'action_label.dart';

Future<String> _bundledChangelog() => rootBundle.loadString('CHANGELOG.md');

/// Carte en tête de liste : ce qui est nouveau dans l'appli depuis la dernière visite. Rien au
/// premier lancement ; « Compris » la range jusqu'à la prochaine nouveauté.
class WhatsNewCard extends StatefulWidget {
  const WhatsNewCard({super.key, required this.store, this.loadChangelog = _bundledChangelog});

  final SeenNewsStore store;
  final Future<String> Function() loadChangelog;

  /// Nombre de lignes montrées ; les autres sont comptées.
  static const shownLines = 5;

  @override
  State<WhatsNewCard> createState() => _WhatsNewCardState();
}

class _WhatsNewCardState extends State<WhatsNewCard> {
  List<NewsLine> _lines = const [];
  Set<int> _all = const {};

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      final vNotes = latestReleaseNotes(await widget.loadChangelog());
      final vSeen = await widget.store.load();
      final vAll = allFingerprints(vNotes);
      if (vSeen == null) {
        await widget.store.save(vAll);

        return;
      }
      if (mounted) {
        setState(() {
          _lines = unseenLines(vNotes, vSeen);
          _all = vAll;
        });
      }
    } on Object {
      // Sans CHANGELOG lisible, il n'y a rien à annoncer
    }
  }

  Future<void> _done() async {
    await widget.store.save(_all);
    if (mounted) {
      setState(() => _lines = const []);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    if (_lines.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vShown = _lines.take(WhatsNewCard.shownLines).toList();

    return Card(
      key: const Key('whats-new'),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              vTexts.whatsNewTitle(_lines.length),
              style: Theme.of(pContext).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final vLine in vShown)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  vTexts.whatsNewLine(vLine.section, vLine.text),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (_lines.length > vShown.length)
              Text(
                vTexts.whatsNewMore(_lines.length - vShown.length),
                style: Theme.of(pContext).textTheme.bodySmall,
              ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('whats-new-done'),
                onPressed: _done,
                child: ActionLabel(Icons.check, vTexts.whatsNewDone),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
