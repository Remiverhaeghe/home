import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/background/notify/notification_actions.dart';
import 'package:home/logic/alert_texts.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/native_action.dart';
import 'package:home/storage/native_inbox.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 18, 30);
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_buttons'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  test('les boutons du service existent en anglais', () {
    final vButtons = serviceButtonsFor(const EnglishAlertTexts());

    expect([for (final vButton in vButtons) vButton.text], ['Away', 'Back']);
  });

  test('la notification propose « Absent » et « Retour »', () {
    expect([for (final vButton in serviceButtons) vButton.text], ['Absent', 'Retour']);
    expect([for (final vButton in serviceButtons) vButton.id], [awayButtonId, backButtonId]);
  });

  test('chaque bouton correspond à une action, un inconnu à aucune', () {
    expect(actionOfButton(awayButtonId), NativeAction.away);
    expect(actionOfButton(backButtonId), NativeAction.back);
    expect(actionOfButton('autre'), isNull);
  });

  test('un bouton dépose sa demande dans la boîte', () async {
    expect(await postButtonAction(vFolder, awayButtonId, vNow), isTrue);

    expect(await NativeInbox(vFolder).take(), [NativeAction.away]);
  });

  test('un bouton inconnu ne dépose rien', () async {
    expect(await postButtonAction(vFolder, 'autre', vNow), isFalse);

    expect(await NativeInbox(vFolder).take(), isEmpty);
  });

  test('les boutons de la notification d\'une alerte dépendent de son type', () {
    expect(alertButtons(AlertKind.acNoEffect).single.id, acOffButtonId);
    expect(alertButtons(AlertKind.windowLeftOpen).single.id, acOffButtonId);
    expect(alertButtons(AlertKind.humidity).single.id, airingButtonId);
    expect(alertButtons(AlertKind.ventilate).single.id, airingButtonId);
    expect(alertButtons(AlertKind.frost), isEmpty);
    expect(alertButtons(AlertKind.silent), isEmpty);
  });

  test('les boutons d\'une alerte suivent la langue choisie', () {
    expect(alertButtons(AlertKind.acNoEffect).single.text, 'Éteindre les clims');
    expect(
      alertButtons(AlertKind.acNoEffect, pTexts: const EnglishAlertTexts()).single.text,
      'Turn the AC off',
    );
    expect(
      alertButtons(AlertKind.humidity, pTexts: const EnglishAlertTexts()).single.text,
      'Remind me to air',
    );
  });

  test('les nouveaux boutons correspondent à leurs actions et déposent leur demande', () async {
    expect(actionOfButton(acOffButtonId), NativeAction.acOff);
    expect(actionOfButton(airingButtonId), NativeAction.airing);

    await postButtonAction(vFolder, acOffButtonId, vNow);
    await postButtonAction(vFolder, airingButtonId, vNow);

    expect(await NativeInbox(vFolder).take(), [NativeAction.acOff, NativeAction.airing]);
  });
}
