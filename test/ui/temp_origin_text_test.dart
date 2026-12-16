import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/l10n/gen/app_localizations.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/temp_origin.dart';
import 'package:home/ui/temp_origin_text.dart';

void main() {
  final vTexts = lookupAppLocalizations(const Locale('fr'));
  final vNow = DateTime(2026, 12, 16, 10);

  PlanDeviceInfo info({TempSource? pSource, String? pModel, DateTime? pAt}) => PlanDeviceInfo(
    kind: PlanDeviceKind.sensor,
    ref: 'a',
    name: 'Salon',
    temp: 20,
    tempSource: pSource,
    tempModel: pModel,
    tempAt: pAt,
  );

  test('un capteur ThermoPro donne son modèle et l\'âge de la mesure', () {
    expect(
      tempOriginText(
        vTexts,
        info(pSource: TempSource.sensor, pModel: 'TP357S', pAt: DateTime(2026, 12, 16, 9, 56)),
        vNow,
      ),
      'TP357S · il y a 4 min',
    );
  });

  test('sans modèle connu, « capteur » ; heures et jours pour les mesures anciennes', () {
    expect(
      tempOriginText(
        vTexts,
        info(pSource: TempSource.sensor, pAt: DateTime(2026, 12, 16, 7)),
        vNow,
      ),
      'capteur · il y a 3 h',
    );
    expect(
      tempOriginText(
        vTexts,
        info(pSource: TempSource.climProbe, pAt: DateTime(2026, 12, 13)),
        vNow,
      ),
      'sonde de la clim · il y a 3 j',
    );
  });

  test('sans heure, la source seule ; sans source, rien', () {
    expect(tempOriginText(vTexts, info(pSource: TempSource.stove), vNow), 'poêle');
    expect(tempOriginText(vTexts, info(), vNow), isNull);
  });
}
