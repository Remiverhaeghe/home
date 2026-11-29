import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/open_window.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/window_rules.dart';
import 'package:home/state/window_rules_controller.dart';
import 'package:home/storage/window_rules_store.dart';

void main() {
  tearDown(() => activeWindowRules = const WindowRules());

  final vStart = DateTime(2026, 11, 29, 10);
  // 20 °C, puis -1 °C en 10 min, puis 40 minutes au frais sans remonter
  final vReadings = [
    Reading(at: vStart, temp: 20, humidity: 50),
    Reading(at: vStart.add(const Duration(minutes: 10)), temp: 19, humidity: 50),
    Reading(at: vStart.add(const Duration(minutes: 30)), temp: 19, humidity: 50),
    Reading(at: vStart.add(const Duration(minutes: 50)), temp: 19, humidity: 50),
  ];
  final vNow = vStart.add(const Duration(minutes: 55));

  test('les seuils de départ sont ceux d\'avant le réglage', () {
    const vRules = WindowRules();

    expect(vRules.dropDegrees, 1.5);
    expect(vRules.withinMinutes, 20);
    expect(vRules.minMinutes, 30);
  });

  test('une chute d\'un degré passe sous le seuil de départ, pas sous un seuil plus fin', () {
    expect(openWindows(vReadings, vNow), isEmpty);
    expect(openWindows(vReadings, vNow, pRules: const WindowRules(dropDegrees: 1)), hasLength(1));
  });

  test('un seuil plus long de durée retient l\'épisode, un plus court le garde', () {
    const vFine = WindowRules(dropDegrees: 1, minMinutes: 60);

    expect(openWindows(vReadings, vNow, pRules: vFine), isEmpty);
    expect(
      openWindows(vReadings, vNow, pRules: const WindowRules(dropDegrees: 1, minMinutes: 20)),
      hasLength(1),
    );
  });

  test('les seuils en vigueur servent quand on n\'en donne pas', () {
    activeWindowRules = const WindowRules(dropDegrees: 1);

    expect(openWindows(vReadings, vNow), hasLength(1));
  });

  test('le fichier se relit, une valeur fausse reprend sa valeur de départ', () {
    const vRules = WindowRules(dropDegrees: 2.5, withinMinutes: 30, minMinutes: 45);

    expect(parseWindowRules(windowRulesJson(vRules)), vRules);
    expect(
      parseWindowRules('{"dropDegrees":9,"withinMinutes":"x","minMinutes":5}'),
      const WindowRules(),
    );
    expect(parseWindowRules('pas du json'), const WindowRules());
    expect(parseWindowRules('[]'), const WindowRules());
    expect(const WindowRules(dropDegrees: 2).hashCode, const WindowRules(dropDegrees: 2).hashCode);
  });

  test('le contrôleur range chaque réglage et le met en vigueur', () async {
    final vStore = MemoryWindowRulesStore();
    final vController = WindowRulesController(vStore);
    await vController.load();

    await vController.setDrop(2);
    await vController.setWithin(30);
    await vController.setMin(60);

    expect(vStore.saved, const WindowRules(dropDegrees: 2, withinMinutes: 30, minMinutes: 60));
    expect(activeWindowRules, vStore.saved);

    await vController.reset();
    expect(activeWindowRules, const WindowRules());
  });
}
