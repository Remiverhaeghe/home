import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/clim_card.dart';

void main() {
  test('chaque mode a une icône, toutes différentes', () {
    final vIcons = {for (final vMode in ClimMode.values) climModeIcon(vMode)};

    expect(vIcons, hasLength(ClimMode.values.length));
    expect(climModeIcon(ClimMode.cool), Icons.ac_unit);
    expect(climModeIcon(ClimMode.fan), Icons.air);
  });
}
