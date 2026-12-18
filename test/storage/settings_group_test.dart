import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/settings_group.dart';

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_settings_group'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  File file(String pName) => File('${vFolder.path}/$pName');

  test('les anciens fichiers sont repris une fois puis effacés', () async {
    file('resume_actif.txt').writeAsStringSync('1');
    file('resume_heure.txt').writeAsStringSync('7');
    final vGroup = SettingsGroup(vFolder, legacy: legacyBackgroundSettings);

    expect(await vGroup.value('resume_heure.txt'), '7');
    expect(file('resume_actif.txt').existsSync(), isFalse);
    expect(file('resume_heure.txt').existsSync(), isFalse);
    expect(jsonDecode(file(backgroundSettingsName).readAsStringSync()), {
      'resume_actif.txt': '1',
      'resume_heure.txt': '7',
    });
  });

  test('une valeur déjà dans le groupe l\'emporte sur un ancien fichier', () async {
    file(backgroundSettingsName).writeAsStringSync(jsonEncode({'resume_heure.txt': '9'}));
    file('resume_heure.txt').writeAsStringSync('7');
    final vGroup = SettingsGroup(vFolder, legacy: legacyBackgroundSettings);

    expect(await vGroup.value('resume_heure.txt'), '9');
    expect(file('resume_heure.txt').existsSync(), isFalse);
  });

  test('écrire, effacer et deux écritures lancées ensemble', () async {
    final vGroup = SettingsGroup(vFolder);
    final vOther = SettingsGroup(vFolder);
    await Future.wait([vGroup.put('a', '1'), vOther.put('b', '2'), vGroup.put('c', '3')]);
    expect(await vGroup.read(), {'a': '1', 'b': '2', 'c': '3'});

    await vGroup.entry('b').delete();
    expect(await vGroup.entry('b').exists(), isFalse);
    await expectLater(vGroup.entry('b').readAsString(), throwsA(isA<PathNotFoundException>()));
    expect(await vGroup.entry('a').readAsString(), '1');
  });

  test('un fichier abîmé repart des valeurs par défaut', () async {
    file(backgroundSettingsName).writeAsStringSync('{pas du json');
    final vGroup = SettingsGroup(vFolder);

    expect(await vGroup.read(), isEmpty);
    await vGroup.put('a', '1');
    expect(await vGroup.value('a'), '1');
  });

  test('les réglages du relevé passent par le fichier commun', () async {
    file('premier_lancement.txt').writeAsStringSync('1');
    final vFiles = BackgroundFiles(vFolder);

    expect(await vFiles.firstRunDone(), isTrue);
    await vFiles.setSummaryStartHour(6);
    await vFiles.setSummaryEnabled(pOn: true);

    expect(await vFiles.summaryStartHour(), 6);
    expect(await vFiles.summaryEnabled(), isTrue);
    expect(file('premier_lancement.txt').existsSync(), isFalse);
    expect(file('resume_heure.txt').existsSync(), isFalse);
    final vSaved = jsonDecode(file(backgroundSettingsName).readAsStringSync()) as Map;
    expect(vSaved['resume_heure.txt'], '6');
  });
}
