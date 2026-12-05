/// Coup de chaud temporaire dans une pièce : douche, bain ou lessive. La température souhaitée
/// monte pendant un temps donné, puis le planning reprend.
library;

import 'dart:convert';

enum BoostKind { shower, bath, laundry, guest, sick, night, wake, goal }

/// Vrai pour une salle de bain ou une salle d'eau, d'après son nom (accents et casse ignorés) :
/// c'est là seulement que douche, bain et lessive ont un sens.
bool isBathroom(String pRoom) {
  final vName = pRoom
      .toLowerCase()
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll(RegExp('[ôö]'), 'o');

  return vName.contains('bain') ||
      vName.contains('douche') ||
      vName.contains("salle d'eau") ||
      vName.contains('salle d eau') ||
      RegExp(r'\b(sdb|sde)\b').hasMatch(vName);
}

/// Usages proposés pour une pièce : douche, bain et lessive dans la salle de bain, invité et
/// enfant malade partout ailleurs.
List<BoostKind> boostKindsFor(String pRoom) => isBathroom(pRoom)
    ? const [BoostKind.shower, BoostKind.bath, BoostKind.laundry]
    : const [BoostKind.guest, BoostKind.sick];

/// Réglage de départ de chaque usage : température en °C et durée en minutes.
({double temp, int minutes}) defaultBoost(BoostKind pKind) => switch (pKind) {
  BoostKind.shower => (temp: 24.0, minutes: 45),
  BoostKind.bath => (temp: 25.0, minutes: 90),
  BoostKind.laundry => (temp: 22.0, minutes: 180),
  BoostKind.guest => (temp: 21.0, minutes: 480),
  // Un enfant malade garde la chambre chaude, nuit comprise : une journée entière par défaut
  BoostKind.sick => (temp: 22.0, minutes: 1440),
  BoostKind.wake => (temp: 20.0, minutes: 75),
  // Un objectif de pièce porte sa propre température et son heure : voir ready_goal.dart
  BoostKind.goal => (temp: 21.0, minutes: 60),
  // La nuit a sa propre température par pièce et dure jusqu'au matin : voir scenarios.dart
  BoostKind.night => (temp: 17.0, minutes: 480),
};

/// Bornes des réglages, par pas de 0,5 °C et de 15 minutes.
const boostMinTemp = 18.0;
const boostMaxTemp = 28.0;
const boostMinMinutes = 15;
const boostMaxMinutes = 240;

/// Un invité reste plus longtemps : jusqu'à douze heures.
const guestMaxMinutes = 720;

/// Un enfant malade : jusqu'à vingt-quatre heures, pour couvrir la nuit.
const sickMaxMinutes = 1440;

/// Durée maximale d'un coup de chaud selon son usage.
int boostMaxFor(BoostKind pKind) => switch (pKind) {
  BoostKind.guest => guestMaxMinutes,
  BoostKind.sick => sickMaxMinutes,
  _ => boostMaxMinutes,
};

/// Avance du réveil en douceur : la pièce chauffe ce temps avant l'heure du réveil. Un repère à
/// ajuster à l'usage, pas une mesure.
const wakeLead = Duration(minutes: 45);

class Boost {
  const Boost({
    required this.host,
    required this.kind,
    required this.temp,
    required this.until,
    this.from,
  });

  /// Adresse de la clim de la pièce.
  final String host;
  final BoostKind kind;
  final double temp;
  final DateTime until;

  /// Début d'un coup de chaud programmé (réveil) ; null quand il part tout de suite.
  final DateTime? from;

  bool isActiveAt(DateTime pNow) => (from == null || !pNow.isBefore(from!)) && pNow.isBefore(until);

  /// Pas fini : en cours, ou programmé pour plus tard.
  bool isLiveAt(DateTime pNow) => pNow.isBefore(until);
}

/// Coups de chaud pas encore finis, programmés compris : ce que l'on garde en rangeant la liste.
List<Boost> liveBoosts(List<Boost> pBoosts, DateTime pNow) => [
  for (final vBoost in pBoosts)
    if (vBoost.isLiveAt(pNow)) vBoost,
];

/// Coups de chaud encore en cours à l'instant [pNow], un par clim (le plus récent l'emporte).
Map<String, Boost> activeBoosts(List<Boost> pBoosts, DateTime pNow) => {
  for (final vBoost in pBoosts)
    if (vBoost.isActiveAt(pNow)) vBoost.host: vBoost,
};

String boostsToJson(List<Boost> pBoosts) => jsonEncode([
  for (final vBoost in pBoosts)
    {
      'host': vBoost.host,
      'kind': vBoost.kind.name,
      'temp': vBoost.temp,
      'until': vBoost.until.toIso8601String(),
      if (vBoost.from != null) 'from': vBoost.from!.toIso8601String(),
    },
]);

/// Lit les coups de chaud ; une entrée abîmée est ignorée.
List<Boost> parseBoosts(Object? pRoot) {
  if (pRoot is! List) {
    return [];
  }
  final rBoosts = <Boost>[];
  for (final vItem in pRoot) {
    if (vItem is! Map<String, dynamic>) {
      continue;
    }
    final vKind = BoostKind.values.where((pKind) => pKind.name == vItem['kind']).firstOrNull;
    final vTemp = vItem['temp'];
    final vUntil = DateTime.tryParse('${vItem['until']}');
    final vHost = vItem['host'];
    if (vKind != null && vTemp is num && vUntil != null && vHost is String && vHost.isNotEmpty) {
      rBoosts.add(
        Boost(
          host: vHost,
          kind: vKind,
          temp: vTemp.toDouble(),
          until: vUntil,
          from: DateTime.tryParse('${vItem['from']}'),
        ),
      );
    }
  }

  return rBoosts;
}
