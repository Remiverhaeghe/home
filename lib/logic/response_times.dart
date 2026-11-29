/// Temps de réponse des appareils de la maison (clims, poêle, relais) : une ligne par requête,
/// pour repérer un Wi-Fi faible avant qu'il ne coupe la commande. Adresses masquées, aucun nom.
library;

/// Nom du fichier où le premier plan et le service d'arrière-plan notent leurs requêtes.
const responseLogName = 'temps-reponse.txt';

/// Nombre de lignes gardées.
const maxResponseLines = 1500;

/// Une requête : quand, vers quelle adresse (déjà masquée), en combien de millisecondes ;
/// [milliseconds] vaut null quand elle a échoué.
class ResponseSample {
  const ResponseSample({required this.at, required this.host, required this.milliseconds});

  final DateTime at;
  final String host;
  final int? milliseconds;

  bool get failed => milliseconds == null;
}

String responseLine(DateTime pAt, String pHost, int? pMilliseconds) =>
    '${pAt.toIso8601String()};$pHost;${pMilliseconds ?? '-'}';

/// Relit le fichier ; une ligne illisible est ignorée.
List<ResponseSample> parseResponses(String pText) {
  final rSamples = <ResponseSample>[];
  for (final vLine in pText.split('\n')) {
    final vParts = vLine.trim().split(';');
    if (vParts.length != 3) {
      continue;
    }
    final vAt = DateTime.tryParse(vParts[0]);
    final vMilliseconds = vParts[2] == '-' ? null : int.tryParse(vParts[2]);
    if (vAt == null || vParts[1].isEmpty || (vParts[2] != '-' && vMilliseconds == null)) {
      continue;
    }
    rSamples.add(ResponseSample(at: vAt, host: vParts[1], milliseconds: vMilliseconds));
  }

  return rSamples;
}

/// Qualité d'une liaison d'après ses réponses.
enum ResponseQuality { good, slow, poor }

/// Résumé d'un appareil sur une fenêtre de temps.
class DeviceResponse {
  const DeviceResponse({
    required this.host,
    required this.total,
    required this.failures,
    required this.medianMs,
    required this.worstMs,
  });

  final String host;
  final int total;
  final int failures;

  /// Médiane des réponses réussies ; null quand aucune n'a abouti.
  final int? medianMs;
  final int? worstMs;

  double get failureRate => total == 0 ? 0 : failures / total;

  ResponseQuality get quality {
    final vMedian = medianMs;
    if (failureRate >= 0.2 || (vMedian != null && vMedian >= 2000) || vMedian == null) {
      return ResponseQuality.poor;
    }
    if (failureRate > 0.05 || vMedian >= 800) {
      return ResponseQuality.slow;
    }

    return ResponseQuality.good;
  }
}

/// Résumé par adresse des requêtes de la fenêtre [pWindow] qui précède [pNow], les plus lentes
/// ou les plus fragiles d'abord.
List<DeviceResponse> summarizeResponses(
  List<ResponseSample> pSamples,
  DateTime pNow, {
  Duration pWindow = const Duration(hours: 24),
}) {
  final vSince = pNow.subtract(pWindow);
  final vByHost = <String, List<ResponseSample>>{};
  for (final vSample in pSamples) {
    if (!vSample.at.isBefore(vSince) && !vSample.at.isAfter(pNow)) {
      vByHost.putIfAbsent(vSample.host, () => []).add(vSample);
    }
  }
  final rSummaries = <DeviceResponse>[];
  for (final vEntry in vByHost.entries) {
    final vTimes = [
      for (final vSample in vEntry.value)
        if (vSample.milliseconds != null) vSample.milliseconds!,
    ]..sort();
    rSummaries.add(
      DeviceResponse(
        host: vEntry.key,
        total: vEntry.value.length,
        failures: vEntry.value.length - vTimes.length,
        medianMs: vTimes.isEmpty ? null : vTimes[vTimes.length ~/ 2],
        worstMs: vTimes.isEmpty ? null : vTimes.last,
      ),
    );
  }
  rSummaries.sort((pA, pB) {
    final vQuality = pB.quality.index.compareTo(pA.quality.index);

    return vQuality != 0 ? vQuality : pA.host.compareTo(pB.host);
  });

  return rSummaries;
}
