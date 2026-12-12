import 'reading.dart';

/// Écart de température (°C) et d'humidité (points) qui, d'un relevé à l'autre, fait douter de la
/// mesure quand les deux relevés d'avant s'accordent.
const spikeTempJump = 6.0;
const spikeHumidityJump = 30.0;

/// Les trois derniers relevés doivent tenir dans ce délai pour juger.
const _spikeWindow = Duration(minutes: 30);

/// Vrai quand le dernier relevé est un saut isolé : les deux précédents s'accordent, et celui-ci
/// s'en écarte d'un coup, sans que rien ne le confirme encore. Un capteur Bluetooth renvoie parfois
/// une valeur absurde ; une vraie fenêtre ouverte ou un vrai gel se confirment au relevé suivant.
bool isLoneSpike(List<Reading> pReadings) {
  if (pReadings.length < 3) {
    return false;
  }
  final vLast = pReadings[pReadings.length - 1];
  final vPrevious = pReadings[pReadings.length - 2];
  final vBefore = pReadings[pReadings.length - 3];
  if (vLast.at.difference(vBefore.at) > _spikeWindow) {
    return false;
  }
  final vAgree =
      (vPrevious.temp - vBefore.temp).abs() < spikeTempJump / 4 &&
      (vPrevious.humidity - vBefore.humidity).abs() < spikeHumidityJump / 4;

  return vAgree &&
      ((vLast.temp - vPrevious.temp).abs() >= spikeTempJump ||
          (vLast.humidity - vPrevious.humidity).abs() >= spikeHumidityJump);
}
