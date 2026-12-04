import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/daikin.dart';
import 'package:home/ui/dashboard_ac_block.dart';

import '../support/localized.dart';

DaikinControl _control({required bool pOn}) => DaikinControl(
  power: pOn,
  modeCode: '4',
  setpoint: '21.0',
  humidity: '--',
  fanRate: 'A',
  fanDirection: '0',
);

void main() {
  const vSalon = AcUnit(name: 'Salon', host: '192.168.1.20');
  const vChambre = AcUnit(name: 'Chambre', host: '192.168.1.21');
  const vBureau = AcUnit(name: 'Bureau', host: '192.168.1.22');

  testWidgets('chaque clim dit si elle est allumée, éteinte ou muette', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardAcBlock(
            units: const [vSalon, vChambre, vBureau],
            controls: {
              vSalon.host: _control(pOn: true),
              vChambre.host: _control(pOn: false),
              vBureau.host: null,
            },
          ),
        ),
      ),
    );

    expect(find.textContaining('Salon : allumée, consigne 21'), findsOneWidget);
    expect(find.text('Chambre : éteinte'), findsOneWidget);
    expect(find.text('Bureau : ne répond pas'), findsOneWidget);
  });

  testWidgets('sans clim, le bloc le dit', (pTester) async {
    await pTester.pumpWidget(
      localized(
        const Scaffold(
          body: DashboardAcBlock(units: [], controls: {}),
        ),
      ),
    );

    expect(find.text('Aucune climatisation ajoutée.'), findsOneWidget);
  });
}
