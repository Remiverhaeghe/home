import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/automations.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/rules_screen.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

void main() {
  late MemoryPlanStore vStore;
  late PlanController vPlan;

  Future<void> open(
    WidgetTester pTester, {
    List<AcUnit> pUnits = const [AcUnit(name: 'Salle de bain', host: '10.0.0.2')],
    List<AutoRule> pRules = const [],
    List<String> pSensorNames = const [],
    List<AcUnit> pCloud = const [],
  }) async {
    pTester.view.physicalSize = const Size(800, 1800);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vAc = AcController(MemoryAcStore(pUnits), FakeDaikinLink());
    await vAc.load();
    vStore = MemoryPlanStore(PlanSettings(rules: pRules));
    vPlan = PlanController(vStore, vAc, SensorsController(MemorySensorStore()));
    await vPlan.load();
    await pTester.pumpWidget(
      localized(RulesScreen(plan: vPlan, ac: vAc, sensorNames: pSensorNames, cloudUnits: pCloud)),
    );
  }

  testWidgets('sans climatisation, l\'écran invite à en ajouter une', (pTester) async {
    await open(pTester, pUnits: []);

    expect(find.textContaining('Ajoute d\'abord une climatisation'), findsOneWidget);
    expect(find.text('Ajouter une règle'), findsNothing);
  });

  testWidgets('sans règle, l\'écran donne un exemple', (pTester) async {
    await open(pTester);

    expect(find.textContaining('Aucune règle'), findsOneWidget);
  });

  testWidgets('ajouter une règle d\'humidité qui coupe la clim', (pTester) async {
    await open(pTester);

    await pTester.tap(find.text('Ajouter une règle'));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.widgetWithText(TextField, 'Seuil'), '70');
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pumpAndSettle();

    final vRule = vStore.saved.rules.single;
    expect(vRule.name, 'Humidité > 70');
    expect(vRule.metric, AutoMetric.humidity);
    expect(vRule.action, AutoActionKind.powerOff);
    expect(find.text('Humidité > 70'), findsOneWidget);
    expect(find.textContaining('Salle de bain : Humidité au-dessus de 70'), findsOneWidget);
  });

  testWidgets('une règle de chauffage avec consigne et température sous un seuil', (pTester) async {
    await open(pTester);

    await pTester.tap(find.text('Ajouter une règle'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Température'));
    await pTester.tap(find.text('sous'));
    await pTester.tap(find.text('Chaud'));
    await pTester.pump();
    await pTester.enterText(find.widgetWithText(TextField, 'Seuil'), '16');
    await pTester.enterText(find.widgetWithText(TextField, 'Consigne en °C (facultatif)'), '19');
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pumpAndSettle();

    final vRule = vStore.saved.rules.single;
    expect(vRule.metric, AutoMetric.temperature);
    expect(vRule.side, AutoSide.below);
    expect(vRule.action, AutoActionKind.heat);
    expect(vRule.setpoint, 19);
  });

  testWidgets('un seuil absent ou hors plage est refusé avec un message', (pTester) async {
    await open(pTester);

    await pTester.tap(find.text('Ajouter une règle'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pump();

    expect(find.text('Le seuil doit être un nombre.'), findsOneWidget);

    await pTester.enterText(find.widgetWithText(TextField, 'Seuil'), '150');
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pump();

    expect(find.textContaining('hors de ce que le capteur mesure'), findsOneWidget);

    await pTester.tap(find.text('Chaud'));
    await pTester.pump();
    await pTester.enterText(find.widgetWithText(TextField, 'Seuil'), '60');
    await pTester.enterText(find.widgetWithText(TextField, 'Consigne en °C (facultatif)'), '50');
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pump();

    expect(find.text('La consigne doit être entre 10 °C et 32 °C.'), findsOneWidget);
    expect(vStore.saved.rules, isEmpty);
  });

  testWidgets('avec plusieurs clims, on choisit celle de la règle', (pTester) async {
    await open(
      pTester,
      pUnits: const [
        AcUnit(name: 'Salon', host: '10.0.0.1'),
        AcUnit(name: 'Chambre', host: '10.0.0.2'),
      ],
    );

    await pTester.tap(find.text('Ajouter une règle'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Salon').last);
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Chambre').last);
    await pTester.pumpAndSettle();
    await pTester.enterText(find.widgetWithText(TextField, 'Seuil'), '65');
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pumpAndSettle();

    expect(vStore.saved.rules.single.acHost, '10.0.0.2');
  });

  testWidgets('annuler le dialogue n\'ajoute rien, supprimer retire la règle', (pTester) async {
    await open(
      pTester,
      pRules: const [
        AutoRule(
          name: 'Bain',
          acHost: '10.0.0.2',
          metric: AutoMetric.humidity,
          side: AutoSide.above,
          threshold: 70,
          action: AutoActionKind.powerOff,
        ),
      ],
    );

    await pTester.tap(find.text('Ajouter une règle'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Annuler'));
    await pTester.pumpAndSettle();

    expect(vPlan.rules, hasLength(1));

    await pTester.tap(find.text('Bain'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byTooltip('Supprimer la règle'));
    await pTester.pump();

    expect(vStore.saved.rules, isEmpty);
    expect(find.textContaining('Aucune règle'), findsOneWidget);
  });

  testWidgets('une règle à conditions se saisit et se lit en logigramme', (pTester) async {
    await open(pTester, pSensorNames: const ['Poêle (9F)']);

    await pTester.tap(find.text('Ajouter une règle'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Température'));
    await pTester.enterText(find.widgetWithText(TextField, 'Seuil'), '20');
    await pTester.tap(find.byKey(const Key('cond-stove-on')));
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('cond-sensor')));
    await pTester.pump();
    await pTester.enterText(find.byKey(const Key('cond-threshold')), '999');
    await pTester.tap(find.byKey(const Key('cond-add')));
    await pTester.pump();

    expect(find.textContaining('seuil de la condition'), findsOneWidget);

    await pTester.enterText(find.byKey(const Key('cond-threshold')), '22');
    await pTester.tap(find.byKey(const Key('cond-add')));
    await pTester.pump();
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pumpAndSettle();

    final vRule = vStore.saved.rules.single;
    expect(vRule.conditions.map((pC) => pC.kind), [
      AutoConditionKind.stoveOn,
      AutoConditionKind.sensor,
    ]);

    await pTester.tap(find.text(vRule.name));
    await pTester.pumpAndSettle();

    expect(find.byKey(Key('rule-flow-${vRule.key}')), findsOneWidget);
    expect(find.text('Le poêle marche'), findsOneWidget);
    expect(find.text('Poêle (9F) : Température au-dessus de 22'), findsOneWidget);
    expect(find.text('et'), findsNWidgets(2));
  });

  testWidgets('une seule condition suffit quand on choisit « au moins une »', (pTester) async {
    await open(pTester, pSensorNames: const ['Poêle (9F)']);

    await pTester.tap(find.text('Ajouter une règle'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Température'));
    await pTester.enterText(find.widgetWithText(TextField, 'Seuil'), '20');

    expect(find.byKey(const Key('cond-mode-any')), findsNothing);

    await pTester.tap(find.byKey(const Key('cond-stove-on')));
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('cond-sensor')));
    await pTester.pump();
    await pTester.enterText(find.byKey(const Key('cond-threshold')), '22');
    await pTester.tap(find.byKey(const Key('cond-add')));
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('cond-mode-any')));
    await pTester.pump();
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pumpAndSettle();

    final vRule = vStore.saved.rules.single;
    expect(vRule.anyCondition, isTrue);

    await pTester.tap(find.text(vRule.name));
    await pTester.pumpAndSettle();

    expect(find.text('et'), findsOneWidget);
    expect(find.text('ou'), findsOneWidget);
  });

  testWidgets('la règle se construit sur ses blocs, une condition se retire d\'une croix', (
    pTester,
  ) async {
    await open(pTester, pSensorNames: const ['Poêle (9F)']);

    await pTester.tap(find.text('Ajouter une règle'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Température'));
    await pTester.enterText(find.widgetWithText(TextField, 'Seuil'), '21');

    expect(find.byKey(const Key('rule-blocks')), findsNothing);

    await pTester.tap(find.byKey(const Key('cond-stove-on')));
    await pTester.pump();

    expect(find.byKey(const Key('rule-blocks')), findsOneWidget);
    expect(find.text('Température au-dessus de 21'), findsOneWidget);
    expect(find.text('Le poêle marche'), findsOneWidget);

    await pTester.enterText(find.widgetWithText(TextField, 'Seuil'), '23');
    await pTester.pump();

    expect(find.text('Température au-dessus de 23'), findsOneWidget);

    await pTester.tap(find.byTooltip('Retirer la condition'));
    await pTester.pump();

    expect(find.byKey(const Key('rule-blocks')), findsNothing);
  });

  testWidgets('une condition ajoutée se retire avant d\'enregistrer', (pTester) async {
    await open(pTester);

    await pTester.tap(find.text('Ajouter une règle'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('cond-stove-off')));
    await pTester.pump();

    expect(find.byTooltip('Retirer la condition'), findsOneWidget);

    await pTester.tap(find.byTooltip('Retirer la condition'));
    await pTester.pump();

    expect(find.byTooltip('Retirer la condition'), findsNothing);
  });

  testWidgets('une clim du compte Daikin se règle en température seulement', (pTester) async {
    await open(
      pTester,
      pCloud: const [AcUnit(name: 'Salon canapé', host: 'onecta:abc')],
    );

    await pTester.tap(find.text('Ajouter une règle'));
    await pTester.pumpAndSettle();
    // La première clim de la liste est celle du réseau : on choisit celle du compte Daikin
    await pTester.tap(find.byType(DropdownButton<String>));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Salon canapé').last);
    await pTester.pumpAndSettle();

    expect(find.text('Humidité'), findsNothing);
    expect(find.textContaining('ne donnent pas l\'humidité'), findsOneWidget);

    await pTester.enterText(find.widgetWithText(TextField, 'Seuil'), '24');
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pumpAndSettle();

    final vRule = vStore.saved.rules.single;
    expect(vRule.acHost, 'onecta:abc');
    expect(vRule.metric, AutoMetric.temperature);
    expect(find.textContaining('Salon canapé : Température au-dessus de 24'), findsOneWidget);
  });

  testWidgets('une règle montre sa dernière commande et se teste à blanc', (pTester) async {
    const vRule = AutoRule(
      name: 'Chaud',
      acHost: '10.0.0.2',
      metric: AutoMetric.temperature,
      side: AutoSide.above,
      threshold: 24,
      action: AutoActionKind.powerOff,
    );
    await open(pTester, pRules: const [vRule]);
    await pTester.tap(find.text('Chaud'));
    await pTester.pumpAndSettle();

    expect(find.text('Aucune commande depuis l\'ouverture de l\'appli.'), findsOneWidget);
    expect(find.byKey(Key('rule-verdict-${vRule.key}')), findsNothing);

    await pTester.tap(find.byKey(Key('rule-test-${vRule.key}')));
    await pTester.pump();

    // La clim d'essai n'est reliée à aucun capteur : l'essai le dit
    expect(find.text('La clim n\'est reliée à aucun capteur.'), findsOneWidget);
  });
}
