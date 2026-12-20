import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/self_test.dart';
import '../storage/detail_log.dart';
import 'level_style.dart';
import 'expandable_text.dart';

/// « Tout tester » : lance les vérifications l'une après l'autre, montre chaque verdict dès qu'il
/// est connu, et écrit le résultat dans le journal détaillé pour le dépannage.
class SelfTestScreen extends StatefulWidget {
  const SelfTestScreen({super.key, required this.checks, this.detail});

  final List<SelfTestCheck> checks;
  final DetailLog? detail;

  @override
  State<SelfTestScreen> createState() => _SelfTestScreenState();
}

class _SelfTestScreenState extends State<SelfTestScreen> {
  var _outcomes = <SelfTestOutcome>[];
  var _running = false;
  var _finished = false;

  Future<void> _run() async {
    setState(() {
      _outcomes = [];
      _running = true;
      _finished = false;
    });
    final vOutcomes = await runSelfTest(
      widget.checks,
      pOnStep: (pOutcome) {
        if (mounted) {
          setState(() => _outcomes = [..._outcomes, pOutcome]);
        }
      },
    );
    await _note(vOutcomes);
    if (mounted) {
      setState(() {
        _running = false;
        _finished = true;
      });
    }
  }

  Future<void> _note(List<SelfTestOutcome> pOutcomes) async {
    try {
      await widget.detail?.note('test', 'essai complet : ${pOutcomes.length} vérification(s)');
      for (final vOutcome in pOutcomes) {
        await widget.detail?.note('test', vOutcome.line);
      }
    } on Object {
      // Le journal ne doit jamais gêner l'essai
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTally = tallyOutcomes(_outcomes);

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.selfTestTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ExpandableText(vTexts.selfTestHelp),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const Key('self-test-run'),
              onPressed: _running ? null : _run,
              icon: const Icon(Icons.play_arrow),
              label: Text(_finished ? vTexts.selfTestAgain : vTexts.selfTestRun),
            ),
          ),
          const SizedBox(height: 12),
          if (_finished)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                vTexts.selfTestSummary(
                  vTally[CheckState.ok]!,
                  vTally[CheckState.warning]!,
                  vTally[CheckState.failed]!,
                ),
                key: const Key('self-test-summary'),
                style: Theme.of(pContext).textTheme.titleMedium,
              ),
            ),
          for (var vIndex = 0; vIndex < widget.checks.length; vIndex++)
            Card(
              child: ListTile(
                key: Key('self-test-$vIndex'),
                leading: _icon(vIndex),
                title: Text(widget.checks[vIndex].title),
                subtitle: vIndex < _outcomes.length
                    ? Text(_outcomes[vIndex].result.detail)
                    : (_running && vIndex == _outcomes.length
                          ? Text(vTexts.selfTestRunning)
                          : null),
              ),
            ),
        ],
      ),
    );
  }

  Widget _levelIcon(StateLevel pLevel) {
    final vStyle = levelStyle(context, pLevel);

    return Icon(vStyle.icon, color: vStyle.color);
  }

  Widget _icon(int pIndex) {
    if (pIndex < _outcomes.length) {
      return switch (_outcomes[pIndex].result.state) {
        CheckState.ok => _levelIcon(StateLevel.ok),
        CheckState.warning => _levelIcon(StateLevel.watch),
        CheckState.failed => _levelIcon(StateLevel.alert),
        CheckState.skipped => const Icon(Icons.remove_circle_outline),
      };
    }
    if (_running && pIndex == _outcomes.length) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }

    return const Icon(Icons.radio_button_unchecked);
  }
}
