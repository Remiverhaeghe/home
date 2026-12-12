/// Climatisations vues par le cloud Daikin Onecta : l'état de chaque unité, et les commandes qu'on
/// peut lui envoyer. Le format est celui de l'API de Daikin Europe, lu avec prudence : un champ
/// absent ou d'un autre type rend la valeur inconnue, jamais une valeur inventée.
library;

import 'dart:convert';

import 'onecta_fan.dart';
import 'onecta_fan_controls.dart';

/// Mode de fonctionnement, avec le nom que Daikin lui donne.
enum OnectaMode {
  auto('auto'),
  dry('dry'),
  cooling('cooling'),
  heating('heating'),
  fanOnly('fanOnly');

  const OnectaMode(this.api);

  final String api;

  /// Chaud, froid et automatique ont une consigne ; sec et ventilation n'en ont pas.
  bool get hasSetpoint => this == auto || this == cooling || this == heating;
}

OnectaMode? onectaModeOf(Object? pName) {
  for (final vMode in OnectaMode.values) {
    if (vMode.api == pName) {
      return vMode;
    }
  }

  return null;
}

/// Consigne du bouton « Allumer à … » : marche, mode et consigne partent ensemble, et seulement ce
/// qui diffère de l'état connu.
const onectaQuickSetpoint = 21.0;

/// Une unité de climatisation du compte.
class OnectaClim {
  const OnectaClim({
    required this.deviceId,
    required this.embeddedId,
    required this.name,
    required this.on,
    this.mode,
    this.setpoint,
    this.minSetpoint = 10,
    this.maxSetpoint = 32,
    this.step = 0.5,
    this.roomTemp,
    this.outdoorTemp,
    this.online = true,
    this.fanInfo,
    this.fan = const {},
  });

  final String deviceId;

  /// Identifiant de l'unité dans l'appareil, pour les commandes.
  final String embeddedId;
  final String name;
  final bool on;
  final OnectaMode? mode;

  /// Consigne du mode en cours ; null pour sec, ventilation ou quand Daikin ne la donne pas.
  final double? setpoint;
  final double minSetpoint;
  final double maxSetpoint;
  final double step;
  final double? roomTemp;
  final double? outdoorTemp;

  /// Le module est joignable par le cloud.
  final bool online;

  /// Ce que le cloud annonce pour le ventilateur et le flux d'air (voir `onectaFanSummary`), pour le
  /// journal détaillé ; null avant une lecture, jamais gardé dans `onecta.json`.
  final String? fanInfo;

  /// Réglages de ventilation et de flux d'air annoncés, par mode (voir `onectaFanSettings`) ; vide
  /// avant une lecture, jamais gardé dans `onecta.json`.
  final Map<String, OnectaFanSettings> fan;

  OnectaClim copyWith({
    bool? on,
    OnectaMode? mode,
    double? setpoint,
    Map<String, OnectaFanSettings>? fan,
  }) => OnectaClim(
    deviceId: deviceId,
    embeddedId: embeddedId,
    name: name,
    on: on ?? this.on,
    mode: mode ?? this.mode,
    setpoint: setpoint ?? this.setpoint,
    minSetpoint: minSetpoint,
    maxSetpoint: maxSetpoint,
    step: step,
    roomTemp: roomTemp,
    outdoorTemp: outdoorTemp,
    online: online,
    fanInfo: fanInfo,
    fan: fan ?? this.fan,
  );

  /// Clé stable d'une unité.
  String get key => '$deviceId/$embeddedId';

  Map<String, Object> toJson() => {
    'deviceId': deviceId,
    'embeddedId': embeddedId,
    'name': name,
    'on': on,
    'mode': ?mode?.api,
    'setpoint': ?setpoint,
    'min': minSetpoint,
    'max': maxSetpoint,
    'step': step,
    'room': ?roomTemp,
    'outdoor': ?outdoorTemp,
    'online': online,
  };

  /// Unité relue dans le fichier ; null si elle est abîmée.
  static OnectaClim? fromJson(Object? pNode) {
    if (pNode is! Map<String, dynamic> ||
        pNode['deviceId'] is! String ||
        pNode['embeddedId'] is! String ||
        pNode['name'] is! String ||
        pNode['on'] is! bool) {
      return null;
    }
    double? number(String pKey) {
      final vValue = pNode[pKey];

      return vValue is num && vValue.isFinite ? vValue.toDouble() : null;
    }

    return OnectaClim(
      deviceId: pNode['deviceId'] as String,
      embeddedId: pNode['embeddedId'] as String,
      name: pNode['name'] as String,
      on: pNode['on'] as bool,
      mode: onectaModeOf(pNode['mode']),
      setpoint: number('setpoint'),
      minSetpoint: number('min') ?? 10,
      maxSetpoint: number('max') ?? 32,
      step: (number('step') ?? 0.5) > 0 ? number('step') ?? 0.5 : 0.5,
      roomTemp: number('room'),
      outdoorTemp: number('outdoor'),
      online: pNode['online'] != false,
    );
  }
}

Object? _value(Object? pNode) => pNode is Map<String, dynamic> ? pNode['value'] : null;

double? _number(Object? pNode) {
  final vValue = _value(pNode);

  return vValue is num && vValue.isFinite ? vValue.toDouble() : null;
}

Map<String, dynamic>? _map(Object? pNode) => pNode is Map<String, dynamic> ? pNode : null;

/// Unités de climatisation d'après la réponse de `GET /gateway-devices`. Une unité illisible est
/// ignorée seule ; une réponse qui n'est pas une liste donne une liste vide.
List<OnectaClim> parseOnectaDevices(String pBody) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pBody);
  } on FormatException {
    return const [];
  }
  if (vRoot is! List) {
    return const [];
  }
  final rClims = <OnectaClim>[];
  for (final vDevice in vRoot) {
    final vDeviceMap = _map(vDevice);
    final vId = vDeviceMap?['id'] ?? vDeviceMap?['_id'];
    final vPoints = vDeviceMap?['managementPoints'];
    if (vId is! String || vId.isEmpty || vPoints is! List) {
      continue;
    }
    final vOnline = _value(vDeviceMap?['isCloudConnectionUp']) != false;
    for (final vPoint in vPoints) {
      final vClim = _clim(vId, vOnline, vDeviceMap?['deviceModel'], vPoint);
      if (vClim != null) {
        rClims.add(vClim);
      }
    }
  }

  return rClims;
}

OnectaClim? _clim(String pDeviceId, bool pOnline, Object? pModel, Object? pPoint) {
  final vPoint = _map(pPoint);
  final vEmbedded = vPoint?['embeddedId'];
  if (vPoint == null ||
      vPoint['managementPointType'] != 'climateControl' ||
      vEmbedded is! String ||
      vEmbedded.isEmpty) {
    return null;
  }
  final vOn = _value(vPoint['onOffMode']);
  if (vOn != 'on' && vOn != 'off') {
    return null;
  }
  final vMode = onectaModeOf(_value(vPoint['operationMode']));
  final vName = _value(vPoint['name']);
  final vSetpointNode = vMode == null || !vMode.hasSetpoint
      ? null
      : _map(
          _map(
            _map(
              _map(_map(_value(vPoint['temperatureControl']))?['operationModes'])?[vMode.api],
            )?['setpoints'],
          )?['roomTemperature'],
        );
  final vSensors = _map(_value(vPoint['sensoryData']));
  final vMin = _number({'value': vSetpointNode?['minValue']});
  final vMax = _number({'value': vSetpointNode?['maxValue']});
  final vStep = _number({'value': vSetpointNode?['stepValue']});

  return OnectaClim(
    deviceId: pDeviceId,
    embeddedId: vEmbedded,
    name: vName is String && vName.trim().isNotEmpty
        ? vName.trim()
        : pModel is String && pModel.isNotEmpty
        ? pModel
        : vEmbedded,
    on: vOn == 'on',
    mode: vMode,
    setpoint: _number(vSetpointNode),
    minSetpoint: vMin ?? 10,
    maxSetpoint: vMax ?? 32,
    step: vStep != null && vStep > 0 ? vStep : 0.5,
    roomTemp: _number(_map(vSensors?['roomTemperature'])),
    outdoorTemp: _number(_map(vSensors?['outdoorTemperature'])),
    online: pOnline,
    fanInfo: onectaFanSummary(vPoint),
    fan: onectaFanSettings(vPoint),
  );
}

/// Une commande : la caractéristique visée et le corps de la requête `PATCH`.
class OnectaCommand {
  const OnectaCommand(this.characteristic, this.body);

  final String characteristic;
  final Map<String, Object> body;
}

OnectaCommand onectaPower({required bool pOn}) =>
    OnectaCommand('onOffMode', {'value': pOn ? 'on' : 'off'});

OnectaCommand onectaModeCommand(OnectaMode pMode) =>
    OnectaCommand('operationMode', {'value': pMode.api});

/// Consigne d'un mode (chaud, froid ou automatique), ramenée au pas de l'unité et à ses bornes.
OnectaCommand? onectaSetpointCommand(OnectaClim pClim, OnectaMode pMode, double pValue) {
  if (!pMode.hasSetpoint || !pValue.isFinite) {
    return null;
  }

  return OnectaCommand('temperatureControl', {
    'value': snapSetpoint(pClim, pValue),
    'path': '/operationModes/${pMode.api}/setpoints/roomTemperature',
  });
}

/// Consigne au pas de l'unité, dans ses bornes.
double snapSetpoint(OnectaClim pClim, double pValue) {
  final vSteps = ((pValue - pClim.minSetpoint) / pClim.step).round();
  final vSnapped = pClim.minSetpoint + vSteps * pClim.step;

  return vSnapped.clamp(pClim.minSetpoint, pClim.maxSetpoint);
}

/// Adresse d'une commande.
String onectaCommandPath(OnectaClim pClim, OnectaCommand pCommand) =>
    '/gateway-devices/${Uri.encodeComponent(pClim.deviceId)}/management-points/'
    '${Uri.encodeComponent(pClim.embeddedId)}/characteristics/${pCommand.characteristic}';

/// Nom français d'un mode, pour l'historique des commandes.
String onectaModeText(OnectaMode pMode) => switch (pMode) {
  OnectaMode.heating => 'chaud',
  OnectaMode.cooling => 'froid',
  OnectaMode.auto => 'automatique',
  OnectaMode.dry => 'sec',
  OnectaMode.fanOnly => 'ventilation',
};
