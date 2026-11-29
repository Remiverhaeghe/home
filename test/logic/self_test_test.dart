import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/self_test.dart';

void main() {
  SelfTestCheck check(String pTitle, CheckResult pResult) =>
      SelfTestCheck(title: pTitle, run: () async => pResult);

  test('les vérifications passent dans l\'ordre et chaque résultat est annoncé aussitôt', () async {
    final vSeen = <String>[];

    final vOutcomes = await runSelfTest([
      check('Service', const CheckResult(CheckState.ok, 'Le service tourne.')),
      check('Batterie', const CheckResult(CheckState.warning, 'Limitée.')),
    ], pOnStep: (pOutcome) => vSeen.add(pOutcome.title));

    expect(vOutcomes.map((pOutcome) => pOutcome.title), ['Service', 'Batterie']);
    expect(vSeen, ['Service', 'Batterie']);
    expect(vOutcomes.last.result.state, CheckState.warning);
  });

  test('une vérification qui lève une erreur est un échec, les suivantes passent quand même', () async {
    final vOutcomes = await runSelfTest([
      SelfTestCheck(title: 'Clim', run: () async => throw StateError('panne')),
      check('Poêle', const CheckResult(CheckState.ok, 'Répond.')),
    ]);

    expect(vOutcomes.first.result.state, CheckState.failed);
    expect(vOutcomes.first.result.detail, 'erreur : StateError');
    expect(vOutcomes.last.result.state, CheckState.ok);
  });

  test('une vérification trop lente est un échec', () async {
    final vOutcomes = await runSelfTest(
      [
        SelfTestCheck(
          title: 'Bluetooth',
          run: () => Completer<CheckResult>().future,
        ),
        check('Poêle', const CheckResult(CheckState.ok, 'Répond.')),
      ],
      pTimeout: const Duration(milliseconds: 20),
    );

    expect(vOutcomes.first.result.state, CheckState.failed);
    expect(vOutcomes.first.result.detail, 'pas de réponse en 0 s');
    expect(vOutcomes.last.result.state, CheckState.ok);
  });

  test('la ligne du journal donne le titre, le verdict, la durée et le détail', () async {
    final vOutcomes = await runSelfTest([
      check('Clim', const CheckResult(CheckState.failed, 'Ne répond pas.')),
    ]);

    expect(vOutcomes.single.line, startsWith('Clim : en échec ('));
    expect(vOutcomes.single.line, endsWith(' ms) Ne répond pas.'));
  });

  test('chaque verdict a son mot dans le journal', () async {
    final vOutcomes = await runSelfTest([
      for (final vState in CheckState.values) check('essai', CheckResult(vState, '.')),
    ]);

    expect(vOutcomes[0].line, contains(' : bon ('));
    expect(vOutcomes[1].line, contains(' : à surveiller ('));
    expect(vOutcomes[2].line, contains(' : en échec ('));
    expect(vOutcomes[3].line, contains(' : non essayé ('));
  });

  test('le décompte range les résultats par verdict', () async {
    final vOutcomes = await runSelfTest([
      check('a', const CheckResult(CheckState.ok, '.')),
      check('b', const CheckResult(CheckState.ok, '.')),
      check('c', const CheckResult(CheckState.failed, '.')),
    ]);

    final vTally = tallyOutcomes(vOutcomes);

    expect(vTally[CheckState.ok], 2);
    expect(vTally[CheckState.failed], 1);
    expect(vTally[CheckState.warning], 0);
    expect(vTally[CheckState.skipped], 0);
  });
}
