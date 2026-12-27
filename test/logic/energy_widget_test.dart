import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/energy_widget.dart';
import 'package:home/logic/week_energy.dart';

void main() {
  test('le JSON du widget donne les kWh arrondis des clims et du poêle', () {
    final vJson = energyWidgetJson(const WeekEnergy(climKwh: 11.6, stoveKwh: 28.4));

    expect(jsonDecode(vJson!), {'clim': 12, 'poele': 28});
  });

  test('une énergie inconnue d\'un côté compte pour zéro', () {
    expect(jsonDecode(energyWidgetJson(const WeekEnergy(climKwh: 5))!), {'clim': 5, 'poele': 0});
  });

  test('sans énergie connue, pas de JSON : le widget le dit', () {
    expect(energyWidgetJson(const WeekEnergy()), isNull);
    expect(energyWidgetJson(const WeekEnergy(climKwh: 0, stoveKwh: 0)), isNull);
  });
}
