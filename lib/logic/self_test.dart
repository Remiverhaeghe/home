/// Essai complet des liaisons de l'appli : une suite de vérifications, lancées l'une après l'autre,
/// dont aucune ne peut empêcher les suivantes. Pur Dart : les vérifications sont fournies.
library;

import 'dart:async';
import 'error_kind.dart';

/// Verdict d'une vérification.
enum CheckState { ok, warning, failed, skipped }

class CheckResult {
  const CheckResult(this.state, this.detail);

  final CheckState state;

  /// Phrase lisible : ce qui a été vu, et quoi faire si ce n'est pas bon.
  final String detail;
}

/// Une vérification : un titre lisible et ce qu'il faut lancer.
class SelfTestCheck {
  const SelfTestCheck({required this.title, required this.run});

  final String title;
  final Future<CheckResult> Function() run;
}

/// Résultat d'une vérification, avec le temps qu'elle a pris.
class SelfTestOutcome {
  const SelfTestOutcome({required this.title, required this.result, required this.took});

  final String title;
  final CheckResult result;
  final Duration took;

  /// Ligne du journal détaillé.
  String get line =>
      '$title : ${_label(result.state)} (${took.inMilliseconds} ms) ${result.detail}';

  static String _label(CheckState pState) => switch (pState) {
    CheckState.ok => 'bon',
    CheckState.warning => 'à surveiller',
    CheckState.failed => 'en échec',
    CheckState.skipped => 'non essayé',
  };
}

/// Délai accordé à chaque vérification.
const selfTestTimeout = Duration(seconds: 25);

/// Lance les vérifications dans l'ordre. Une vérification qui lève une erreur ou qui dépasse
/// [pTimeout] devient un échec, et les suivantes sont lancées quand même. [pOnStep] reçoit chaque
/// résultat dès qu'il est connu.
Future<List<SelfTestOutcome>> runSelfTest(
  List<SelfTestCheck> pChecks, {
  void Function(SelfTestOutcome pOutcome)? pOnStep,
  Duration pTimeout = selfTestTimeout,
}) async {
  final rOutcomes = <SelfTestOutcome>[];
  for (final vCheck in pChecks) {
    final vWatch = Stopwatch()..start();
    final vResult = await _runOne(vCheck, pTimeout);
    final vOutcome = SelfTestOutcome(title: vCheck.title, result: vResult, took: vWatch.elapsed);
    rOutcomes.add(vOutcome);
    pOnStep?.call(vOutcome);
  }

  return rOutcomes;
}

Future<CheckResult> _runOne(SelfTestCheck pCheck, Duration pTimeout) async {
  try {
    return await pCheck.run().timeout(pTimeout);
  } on TimeoutException {
    return CheckResult(CheckState.failed, 'pas de réponse en ${pTimeout.inSeconds} s');
  } on Object catch (pError) {
    return CheckResult(CheckState.failed, 'erreur : ${errorKind(pError)}');
  }
}

/// Nombre de vérifications par verdict.
Map<CheckState, int> tallyOutcomes(List<SelfTestOutcome> pOutcomes) => {
  for (final vState in CheckState.values)
    vState: pOutcomes.where((pOutcome) => pOutcome.result.state == vState).length,
};
