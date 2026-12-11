import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/clim_timers.dart';
import 'package:home/logic/daikin.dart';
import 'package:home/logic/timers_widget.dart';
import 'package:home/logic/units.dart';
import 'package:intl/date_symbol_data_local.dart';

// 2026-12-07 est un lundi
const _all = {1, 2, 3, 4, 5, 6, 7};

ClimTimer _timer(int pMinute, {bool pOn = true, double? pSetpoint = 21, Set<int> pDays = _all}) =>
    ClimTimer(
      host: 'onecta:salon',
      weekdays: pDays,
      minute: pMinute,
      on: pOn,
      mode: pOn ? DaikinMode.heat : null,
      setpoint: pSetpoint,
    );

Map<String, Object?> _decode(String? pJson) => jsonDecode(pJson!) as Map<String, Object?>;

void main() {
  setUpAll(initializeDateFormatting);

  final vNow = DateTime(2026, 12, 7, 8, 30);
  final vUnits = Units();
  const vNames = {'onecta:salon': 'Salon'};

  String? json(List<ClimTimer> pTimers, [DateTime? pAt]) =>
      timersWidgetJson(pTimers: pTimers, pNames: vNames, pNow: pAt ?? vNow, pUnits: vUnits);

  test('les programmations qui restent aujourd\'hui, dans l\'ordre, avec le nom de la clim', () {
    final vData = _decode(json([_timer(22 * 60, pOn: false), _timer(7 * 60), _timer(18 * 60)]));

    expect(vData['demain'], isFalse);
    final vLines = vData['lignes']! as List<Object?>;
    expect(vLines, hasLength(2));
    expect((vLines[0]! as Map)['clim'], 'Salon');
    expect((vLines[0]! as Map)['action'], startsWith('Marche'));
    expect((vLines[1]! as Map)['action'], 'Arrêt');
  });

  test('journée finie : celles de demain', () {
    final vData = _decode(json([_timer(7 * 60)], DateTime(2026, 12, 7, 23)));

    expect(vData['demain'], isTrue);
    expect(vData['lignes'], hasLength(1));
  });

  test('demain ne compte que les jours choisis', () {
    expect(
      json([
        _timer(7 * 60, pDays: {1}),
      ], DateTime(2026, 12, 7, 23)),
      isNull,
    );
  });

  test('sans programmation, aucun fichier', () {
    expect(json(const []), isNull);
  });

  test('au plus cinq lignes, et l\'adresse quand la clim est inconnue', () {
    final vTimers = [for (var vHour = 10; vHour < 18; vHour++) _timer(vHour * 60, pSetpoint: null)];
    final vData = _decode(
      timersWidgetJson(pTimers: vTimers, pNames: const {}, pNow: vNow, pUnits: vUnits),
    );
    final vLines = vData['lignes']! as List<Object?>;

    expect(vLines, hasLength(timersWidgetLines));
    expect((vLines.first! as Map)['clim'], 'onecta:salon');
    expect((vLines.first! as Map)['action'], 'Marche');
  });
}
