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
