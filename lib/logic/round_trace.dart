/// Trace des tours de relevé Bluetooth : une ligne par tour, gardée plusieurs jours. Le journal
/// détaillé ne garde que quelques heures ; cette trace dit, d'un jour à l'autre, si les tours
/// partent à l'heure, si le Bluetooth entend les capteurs, et si l'appli était ouverte ou non.
/// Aucun nom de capteur, aucune mesure.
library;

/// Nom du fichier de la trace, dans le dossier privé de l'appli.
const roundTraceName = 'tours-bluetooth.txt';

/// Nombre de lignes gardées : une dizaine de jours à un tour toutes les cinq minutes.
const maxRoundTraceLines = 3000;

/// Un tour est dit retardé quand il part après [lateFactor] fois le rythme prévu.
const lateFactor = 2;

/// Un tour de relevé : [gapSeconds] vaut null au premier tour depuis le démarrage du service,
/// [heard] quand aucune écoute n'a eu lieu, [exempt] quand l'état de l'économie de batterie
/// n'a pas pu être lu.
class RoundTrace {
  const RoundTrace({
    required this.at,
    required this.gapSeconds,
    required this.seconds,
    required this.dueMinutes,
    required this.radio,
    required this.appOpen,
    required this.exempt,
    required this.expected,
    required this.heard,
    required this.read,
    required this.events,
  });

  final DateTime at;
  final int? gapSeconds;
  final int seconds;
  final int dueMinutes;
  final String radio;
  final bool appOpen;
  final bool? exempt;
  final int expected;
  final int? heard;
  final int read;
  final int events;

  /// Tous les capteurs suivis ont été lus.
  bool get complete => expected > 0 && read >= expected;

  /// Aucun capteur lu alors que des capteurs sont suivis.
  bool get empty => expected > 0 && read == 0;

  /// Le tour est parti bien après l'heure prévue : Android a retardé le service.
  bool get late => gapSeconds != null && gapSeconds! > dueMinutes * 60 * lateFactor;
}

String _flag(bool? pValue) => pValue == null ? '-' : (pValue ? '1' : '0');

bool? _parseFlag(String pText) => switch (pText) {
  '1' => true,
  '0' => false,
  _ => null,
};

/// Une ligne : heure; écart avec le tour précédent (s); durée (s); rythme prévu (min); état du
/// Bluetooth; appli ouverte; économie de batterie désactivée; suivis; entendus; lus; états de
/// connexion remontés.
String roundTraceLine(RoundTrace pTrace) =>
    '${pTrace.at.toIso8601String()};${pTrace.gapSeconds ?? '-'};${pTrace.seconds};'
    '${pTrace.dueMinutes};${pTrace.radio.replaceAll(';', ',')};${_flag(pTrace.appOpen)};'
    '${_flag(pTrace.exempt)};${pTrace.expected};${pTrace.heard ?? '-'};${pTrace.read};'
    '${pTrace.events}';

/// Relit la trace ; une ligne illisible est ignorée.
List<RoundTrace> parseRoundTrace(String pText) {
  final rTraces = <RoundTrace>[];
  for (final vLine in pText.split('\n')) {
    final vParts = vLine.trim().split(';');
    if (vParts.length != 11) {
      continue;
    }
    final vAt = DateTime.tryParse(vParts[0]);
    final vGap = vParts[1] == '-' ? null : int.tryParse(vParts[1]);
    final vSeconds = int.tryParse(vParts[2]);
    final vDue = int.tryParse(vParts[3]);
    final vExpected = int.tryParse(vParts[7]);
    final vHeard = vParts[8] == '-' ? null : int.tryParse(vParts[8]);
    final vRead = int.tryParse(vParts[9]);
    final vEvents = int.tryParse(vParts[10]);
    if (vAt == null ||
        vSeconds == null ||
        vDue == null ||
        vExpected == null ||
        vRead == null ||
        vEvents == null ||
        (vParts[1] != '-' && vGap == null) ||
        (vParts[8] != '-' && vHeard == null)) {
      continue;
    }
    rTraces.add(
      RoundTrace(
        at: vAt,
        gapSeconds: vGap,
        seconds: vSeconds,
        dueMinutes: vDue,
        radio: vParts[4],
        appOpen: _parseFlag(vParts[5]) ?? false,
        exempt: _parseFlag(vParts[6]),
        expected: vExpected,
        heard: vHeard,
        read: vRead,
        events: vEvents,
      ),
    );
  }

  return rTraces;
}

/// Bilan des tours d'une fenêtre de temps.
class RoundTraceSummary {
  const RoundTraceSummary({
    required this.rounds,
    required this.complete,
    required this.empty,
    required this.late,
    required this.withAppOpen,
    required this.emptyWithAppOpen,
    required this.longestGapMinutes,
    required this.heardNone,
    required this.listened,
  });

  final int rounds;
  final int complete;
  final int empty;
  final int late;
  final int withAppOpen;
  final int emptyWithAppOpen;
  final int longestGapMinutes;

  /// Écoutes qui n'ont entendu aucun capteur, sur [listened] écoutes faites.
  final int heardNone;
  final int listened;

  int get partial => rounds - complete - empty;

  int get emptyWithAppClosed => empty - emptyWithAppOpen;
}

/// Résume les tours de [pTraces] des [pWindow] dernières heures avant [pNow].
RoundTraceSummary summarizeRoundTrace(
  List<RoundTrace> pTraces,
  DateTime pNow, {
  Duration pWindow = const Duration(hours: 24),
}) {
  final vSince = pNow.subtract(pWindow);
  final vRecent = [
    for (final vTrace in pTraces)
      if (!vTrace.at.isBefore(vSince)) vTrace,
  ]..sort((pA, pB) => pA.at.compareTo(pB.at));
  var vLongest = 0;
  for (var vIndex = 1; vIndex < vRecent.length; vIndex++) {
    final vMinutes = vRecent[vIndex].at.difference(vRecent[vIndex - 1].at).inMinutes;
    if (vMinutes > vLongest) {
      vLongest = vMinutes;
    }
  }
  final vListened = vRecent.where((pTrace) => pTrace.heard != null).toList();

  return RoundTraceSummary(
    rounds: vRecent.length,
    complete: vRecent.where((pTrace) => pTrace.complete).length,
    empty: vRecent.where((pTrace) => pTrace.empty).length,
    late: vRecent.where((pTrace) => pTrace.late).length,
    withAppOpen: vRecent.where((pTrace) => pTrace.appOpen).length,
    emptyWithAppOpen: vRecent.where((pTrace) => pTrace.empty && pTrace.appOpen).length,
    longestGapMinutes: vLongest,
    heardNone: vListened.where((pTrace) => pTrace.heard == 0).length,
    listened: vListened.length,
  );
}

/// Lignes du rapport de problème : le bilan des vingt-quatre dernières heures.
List<String> roundTraceReportLines(RoundTraceSummary pSummary) {
  if (pSummary.rounds == 0) {
    return ['Aucun tour noté dans les 24 dernières heures.'];
  }

  return [
    '${pSummary.rounds} tours : ${pSummary.complete} complets, ${pSummary.partial} partiels, '
        '${pSummary.empty} sans aucune mesure',
    'Sans mesure : ${pSummary.emptyWithAppOpen} appli ouverte, '
        '${pSummary.emptyWithAppClosed} appli fermée',
    'Tours retardés par Android : ${pSummary.late}, plus long silence '
        '${pSummary.longestGapMinutes} min',
    'Écoutes sans aucun capteur entendu : ${pSummary.heardNone} sur ${pSummary.listened}',
  ];
}
