import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/dashboard_prefs.dart';
import 'package:home/logic/sun_arc.dart';
import 'package:home/logic/sun_times.dart';
import 'package:home/state/dashboard_prefs_controller.dart';
import 'package:home/storage/dashboard_prefs_store.dart';

void main() {
  test('au départ les quatre premiers blocs sont montrés', () {
    expect(const DashboardPrefs().shown, defaultDashBlocks);
  });

  test('le fichier se relit, un bloc inconnu ou répété est ignoré', () {
    const vPrefs = DashboardPrefs(shown: [DashBlock.saint, DashBlock.weather]);

    expect(parseDashboardPrefs(dashboardPrefsJson(vPrefs)).shown, [
      DashBlock.saint,
      DashBlock.weather,
    ]);
    expect(parseDashboardPrefs('{"shown":["sun","inconnu","sun","house"]}').shown, [
      DashBlock.sun,
      DashBlock.house,
    ]);
    expect(parseDashboardPrefs('{"shown":[]}').shown, isEmpty);
  });

  test('un fichier abîmé redonne l\'accueil de départ', () {
    expect(parseDashboardPrefs('pas du json').shown, defaultDashBlocks);
    expect(parseDashboardPrefs('[]').shown, defaultDashBlocks);
    expect(parseDashboardPrefs('{"shown":3}').shown, defaultDashBlocks);
  });

  test('le contrôleur cache, remet, déplace et range', () async {
    final vStore = MemoryDashboardPrefsStore();
    final vController = DashboardPrefsController(vStore);
    await vController.load();

    await vController.setShown(DashBlock.sun, pShown: false);
    expect(vController.prefs.shown, [DashBlock.weather, DashBlock.saint, DashBlock.house]);
    expect(vStore.saved.shown, vController.prefs.shown);

    await vController.setShown(DashBlock.sun, pShown: true);
    expect(vController.prefs.shown.last, DashBlock.sun);

    await vController.move(DashBlock.sun, -1);
    expect(vController.prefs.shown, [
      DashBlock.weather,
      DashBlock.saint,
      DashBlock.sun,
      DashBlock.house,
    ]);
    await vController.move(DashBlock.weather, -1);
    await vController.move(DashBlock.house, 1);
    expect(vController.prefs.shown.first, DashBlock.weather);
    expect(vController.prefs.shown.last, DashBlock.house);

    await vController.reset();
    expect(vController.prefs.shown, defaultDashBlocks);
  });

  test('le soleil avance du lever au coucher, et n\'est pas là la nuit', () {
    final vTimes = SunTimes(sunrise: DateTime(2026, 11, 29, 8), sunset: DateTime(2026, 11, 29, 17));

    expect(sunProgress(vTimes, DateTime(2026, 11, 29, 7, 59)), isNull);
    expect(sunProgress(vTimes, DateTime(2026, 11, 29, 8)), 0);
    expect(sunProgress(vTimes, DateTime(2026, 11, 29, 12, 30)), 0.5);
    expect(sunProgress(vTimes, DateTime(2026, 11, 29, 17)), 1);
    expect(sunProgress(vTimes, DateTime(2026, 11, 29, 17, 1)), isNull);
    expect(dayLength(vTimes), const Duration(hours: 9));
    expect(
      sunProgress(
        SunTimes(sunrise: DateTime(2026, 11, 29, 8), sunset: DateTime(2026, 11, 29, 8)),
        DateTime(2026, 11, 29, 8),
      ),
      isNull,
    );
  });
}
