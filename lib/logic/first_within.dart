/// Première valeur d'un flux, avec une limite de temps, sans jamais laisser l'écoute ouverte.
library;

import 'dart:async';

/// Attend la première valeur de [pStream] pendant au plus [pWait]. Contrairement à
/// `stream.first.timeout(...)`, l'écoute est fermée dans tous les cas (valeur, erreur, fin du flux
/// ou délai dépassé) : un flux Bluetooth laissé ouvert garde la connexion du capteur, qui n'en
/// accepte qu'une, et les essais suivants échouent.
Future<T> firstWithin<T>(Stream<T> pStream, Duration pWait) async {
  final vDone = Completer<T>();
  final vTimer = Timer(pWait, () {
    if (!vDone.isCompleted) {
      vDone.completeError(TimeoutException('Aucune valeur reçue', pWait));
    }
  });
  final vListening = pStream.listen(
    (pValue) {
      if (!vDone.isCompleted) {
        vDone.complete(pValue);
      }
    },
    onError: (Object pError, StackTrace pStack) {
      if (!vDone.isCompleted) {
        vDone.completeError(pError, pStack);
      }
    },
    onDone: () {
      if (!vDone.isCompleted) {
        vDone.completeError(StateError('Le flux s\'est terminé sans valeur'));
      }
    },
  );
  try {
    return await vDone.future;
  } finally {
    vTimer.cancel();
    await vListening.cancel();
  }
}

/// Rassemble les valeurs de [pStream] pendant au plus [pTotal] en tout (et jusqu'à [pMax] valeurs),
/// puis ferme l'écoute. `stream.timeout` ne mesure que le silence entre deux valeurs : une
/// recherche qui ne démarre jamais pouvait durer un quart d'heure. La fermeture n'est pas attendue,
/// pour ne pas rester bloqué derrière un flux qui n'a pas démarré.
Future<List<T>> collectWithin<T>(Stream<T> pStream, Duration pTotal, {int? pMax}) {
  final vDone = Completer<List<T>>();
  final rValues = <T>[];
  late final StreamSubscription<T> vListening;
  final vTimer = Timer(pTotal, () {
    if (!vDone.isCompleted) {
      vDone.complete(rValues);
    }
  });
  vListening = pStream.listen(
    (pValue) {
      rValues.add(pValue);
      if (pMax != null && rValues.length >= pMax && !vDone.isCompleted) {
        vDone.complete(rValues);
      }
    },
    onError: (Object pError, StackTrace pStack) {
      if (!vDone.isCompleted) {
        vDone.complete(rValues);
      }
    },
    onDone: () {
      if (!vDone.isCompleted) {
        vDone.complete(rValues);
      }
    },
  );

  return vDone.future.whenComplete(() {
    vTimer.cancel();
    unawaited(vListening.cancel().catchError((Object _) {}));
  });
}
