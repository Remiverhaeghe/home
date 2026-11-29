import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/background/notification_actions.dart';
import 'package:home/logic/native_action.dart';
import 'package:home/storage/native_inbox.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 18, 30);
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_buttons'));
  tearDown(() => vFolder.deleteSync(recursive: true));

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
}
