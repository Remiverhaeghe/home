/// Alerte « pile faible » : les capteurs suivis dont la dernière annonce disait pile faible. Le
/// palier vient de l'annonce Bluetooth (voir `parseAdvertisementBattery`) ; il n'est établi que pour
/// « pleine », les autres paliers restent à confirmer sur un capteur dont la pile baisse.
library;

import 'battery_notes.dart';
import 'tp357.dart';

/// Au-delà, une annonce est trop ancienne pour dire que la pile est faible aujourd'hui.
const lowBatteryMaxAge = Duration(days: 2);

/// Rappel de la notification tant que la pile reste faible.
const lowBatteryNotifyEvery = Duration(hours: 24);

/// Noms des capteurs suivis dont la pile est annoncée faible depuis moins de [lowBatteryMaxAge].
List<String> lowBatterySensors(
  Map<String, BatteryNote> pNotes,
  List<String> pFollowed,
  DateTime pNow,
) => [
  for (final vName in pFollowed)
    if (pNotes[vName] case final BatteryNote vNote
        when vNote.level == Tp357Battery.low && pNow.difference(vNote.at) <= lowBatteryMaxAge)
      vName,
];

/// Titre et texte de la notification.
({String title, String body}) lowBatteryNotice(List<String> pNames) => (
  title: pNames.length == 1 ? 'Une pile est faible' : '${pNames.length} piles sont faibles',
  body: '${pNames.join(', ')}. Change la pile du capteur pour ne pas perdre de relevés.',
);
