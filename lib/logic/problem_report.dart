import 'heating_costs.dart';
import 'probes.dart';
import 'read_health.dart';
import 'round_trace.dart';

/// Lignes du journal détaillé gardées dans le rapport : les plus récentes.
const reportDetailLines = 200;

String _two(int pValue) => pValue.toString().padLeft(2, '0');

String _stamp(DateTime pAt) =>
    '${pAt.year}-${_two(pAt.month)}-${_two(pAt.day)} ${_two(pAt.hour)}:${_two(pAt.minute)}';

/// Rapport de problème : un seul fichier texte à joindre à un signalement. Version, réglages du
/// relevé, santé de chaque capteur, erreurs et fin du journal détaillé. Rien d'autre : pas de
/// mesures, pas d'adresses du réseau, pas de clés. Les noms des capteurs y figurent.
String buildProblemReport({
  required DateTime pNow,
  required String pVersion,
  required ReadHealth pHealth,
  required int pReadMinutes,
  required OffPeak? pQuiet,
  required bool pSummaryOn,
  required String pErrors,
  required String pDetail,
  ProbeLog pProbes = const ProbeLog(),
  int? pFollowed,
  List<RoundTrace> pRounds = const [],
}) {
  final vLines = <String>[
    'Rapport de problème Home',
    'Version : $pVersion',
    'Date : ${_stamp(pNow)}',
    '',
    'Réglages',
    pReadMinutes == autoReadInterval
        ? 'Relevé : automatique'
        : 'Relevé : toutes les $pReadMinutes minutes',
    pQuiet == null
        ? 'Heures silencieuses : aucune'
        : 'Heures silencieuses : de ${pQuiet.startHour} h à ${pQuiet.endHour} h',
    'Résumé du matin : ${pSummaryOn ? 'oui' : 'non'}',
    if (pFollowed != null)
      'Capteurs relevés en arrière-plan : $pFollowed'
          '${pFollowed == 0 ? ' (aucun relevé appli fermée)' : ''}',
    '',
    'Santé du relevé',
  ];
  if (pHealth.sensors.isEmpty) {
    vLines.add('Aucun tour de relevé noté.');
  }
  for (final vEntry in pHealth.sensors.entries) {
    final vHealth = vEntry.value;
    final vToday = vHealth.today(pNow);
    final vQuality = linkQuality(vHealth, pNow);
    vLines.addAll([
      '${vEntry.key} : '
          'dernier relevé ${vHealth.lastOk == null ? 'jamais' : _stamp(vHealth.lastOk!)}, '
          '${vHealth.streak} tours manqués d\'affilée, '
          'aujourd\'hui ${vToday.ok} réussis et ${vToday.missed} manqués'
          '${vToday.away == 0 ? '' : ', ${vToday.away} sans aucun capteur (téléphone loin ?)'}'
          '${vQuality == null ? '' : ', liaison ${_qualityName(vQuality)}'}',
    ]);
  }
  vLines
    ..add('')
    ..add('Tours Bluetooth')
    ..addAll(roundTraceReportLines(summarizeRoundTrace(pRounds, pNow)))
    ..add('')
    ..add('Sondes du poêle et des clims');
  if (pProbes.series.isEmpty) {
    vLines.add('Aucun relevé de sonde.');
  }
  var vClim = 0;
  for (final vEntry in pProbes.series.entries) {
    // Le nom d'une clim est son adresse : le rapport se joint à un signalement, on la tait.
    final vName = vEntry.key == stoveProbeId ? 'poêle' : 'clim ${++vClim}';
    final vLast = pProbes.lastOf(vEntry.key);
    vLines.add(
      '$vName : ${vEntry.value.length} relevés, '
      'dernier ${vLast == null ? 'jamais' : _stamp(vLast.at)}'
      '${vLast?.humidity == null ? '' : ', humidité donnée'}',
    );
  }
  final vDetail = pDetail.trim().split('\n');
  vLines.addAll([
    '',
    'Erreurs',
    pErrors.trim().isEmpty ? 'Aucune.' : pErrors.trim(),
    '',
    'Journal détaillé (${vDetail.length > reportDetailLines ? 'les $reportDetailLines dernières lignes' : 'complet'})',
    pDetail.trim().isEmpty
        ? 'Vide : activer le journal détaillé dans À propos.'
        : vDetail
              .skip(vDetail.length > reportDetailLines ? vDetail.length - reportDetailLines : 0)
              .join('\n'),
  ]);

  return vLines.join('\n');
}

String _qualityName(LinkQuality pQuality) => switch (pQuality) {
  LinkQuality.good => 'bonne',
  LinkQuality.fragile => 'fragile',
  LinkQuality.lost => 'perdue',
};
