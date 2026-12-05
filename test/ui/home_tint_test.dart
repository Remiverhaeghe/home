import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/home_tone.dart';
import 'package:home/ui/home_tint.dart';

void main() {
  final vLight = ColorScheme.fromSeed(seedColor: Colors.teal);
  final vDark = ColorScheme.fromSeed(seedColor: Colors.teal, brightness: Brightness.dark);

  test('au confort ou sans relevé, le fond reste celui du thème', () {
    expect(homeBackground(vLight, HomeTone.comfort), vLight.surface);
    expect(homeBackground(vLight, HomeTone.unknown), vLight.surface);
  });

  test('fraîche, chaude et en alerte, le fond se teinte, chacune à sa façon', () {
    final vCold = homeBackground(vLight, HomeTone.cold);
    final vWarm = homeBackground(vLight, HomeTone.warm);
    final vAlert = homeBackground(vLight, HomeTone.alert);

    expect({vCold, vWarm, vAlert, vLight.surface}, hasLength(4));
    // Fraîche : plus de bleu que de rouge ; chaude : l'inverse.
    expect(vCold.b, greaterThan(vCold.r));
    expect(vWarm.r, greaterThan(vWarm.b));
  });

  test('la teinte est plus appuyée sur fond sombre', () {
    final vOnLight = homeBackground(vLight, HomeTone.cold);
    final vOnDark = homeBackground(vDark, HomeTone.cold);

    expect((vOnDark.b - vDark.surface.b).abs(), greaterThan((vOnLight.b - vLight.surface.b).abs()));
  });
}
