import 'dart:async';

/// Où part l'échec d'une tâche lancée sans attente : le journal d'erreurs de l'appli, branché au
/// démarrage. Sans branchement (tests, service d'arrière-plan), l'échec est simplement ignoré.
void Function(String pContext, Object pError, StackTrace pStack)? onFireFailure;

/// Lance [pTask] sans l'attendre et note son échec avec son contexte, au lieu de le laisser
/// remonter sans dire d'où il vient. Ne lève jamais.
void fireAndLog(String pContext, Future<void> pTask) {
  unawaited(_watch(pContext, pTask));
}

Future<void> _watch(String pContext, Future<void> pTask) async {
  try {
    await pTask;
  } on Object catch (pError, pStack) {
    try {
      onFireFailure?.call(pContext, pError, pStack);
    } on Object {
      // Le journal ne doit jamais faire échouer ce qu'il note
    }
  }
}

/// Délai minimal entre deux notes d'un même endroit, pour qu'une panne qui se répète à chaque tour
/// ne remplisse pas le journal.
const quietFailureGap = Duration(hours: 1);

final _quietSeen = <String, DateTime>{};

/// Note dans le journal d'erreurs une erreur que l'appli rattrape et surmonte (fichier occupé,
/// Bluetooth coupé, demande perdue) : elle ne bloque rien, mais elle se voit. Une note par endroit
/// et par heure au plus ; ne lève jamais.
void noteQuietFailure(
  String pContext,
  Object pError,
  StackTrace pStack, {
  DateTime Function() pClock = DateTime.now,
}) {
  final vNow = pClock();
  final vLast = _quietSeen[pContext];
  if (vLast != null && vNow.difference(vLast) < quietFailureGap) {
    return;
  }
  _quietSeen[pContext] = vNow;
  try {
    onFireFailure?.call(pContext, pError, pStack);
  } on Object {
    // Le journal ne doit jamais faire échouer ce qu'il note
  }
}

/// Oublie les notes déjà faites ; pour les tests.
void resetQuietFailures() => _quietSeen.clear();
